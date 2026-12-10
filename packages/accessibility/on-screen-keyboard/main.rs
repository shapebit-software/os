// The on-screen keyboard's helper, which runs while the keyboard shows
// (shell-extension/OnScreenKeyboard.qml), between it on standard input and output, one
// JSON line or command a line, and the system:
//
// - The keycaps of a layout, from xkb, so that they follow the active one:
//   "layout fr(azerty)" answers {"rows": [[{text, shifted, sym, shiftedSym,
//   code}, ...], ...]}, the letter rows' keys as xkb types them, with Shift
//   and without, and their key codes.
// - Fcitx5's on-screen keyboard (its virtualkeyboard addon): it owns
//   org.fcitx.Fcitx5.VirtualKeyboard, so Fcitx5 tells it what the input method
//   is composing, which it passes on as {"preedit": text}, {"caret": index},
//   and {"candidates": [...], "hasPrev", "hasNext", "cursor"}; and it hands
//   Fcitx5 the keys pressed while an input method is active, "key SYM CODE
//   STATE", which go into the focused text field as a physical keyboard's do,
//   and the choices, "select INDEX", "prev", "next". "show" and "hide" tell
//   Fcitx5 the keyboard is in use, so that its candidates come here rather
//   than beside the text.
//
// Fcitx5's calls come on zbus's thread; the keyboard's lines on the main
// thread. It ends with its standard input.

use std::io::BufRead;
use std::time::Duration;

use plumbing::lines::emit as tell;
use serde_json::{Value, json};
use xkbcommon::xkb;
use zbus::fdo::RequestNameFlags;

const NAME: &str = "org.fcitx.Fcitx5.VirtualKeyboard";
const PATH: &str = "/org/fcitx/virtualkeyboard/impanel";
const BACKEND: [&str; 3] = [
    "org.fcitx.Fcitx5.VirtualKeyboardBackend",
    "/virtualkeyboard",
    "org.fcitx.Fcitx5.VirtualKeyboardBackend1",
];
const FCITX: [&str; 3] = [
    "org.fcitx.Fcitx5",
    "/virtualkeyboard",
    "org.fcitx.Fcitx.VirtualKeyboard1",
];
// The letter rows of a keyboard by xkb key code (evdev's + 8): AD01 to AD12,
// AC01 to AC11, AB01 to AB10.
const ROWS: [std::ops::Range<u32>; 3] = [24..36, 38..49, 52..62];

/// The letter rows of a layout, such as "us" or "fr(azerty)", or None when
/// xkb has no such layout.
fn keycaps(layout: &str) -> Option<Value> {
    let (name, variant) = layout.split_once('(').unwrap_or((layout, ""));
    let variant = variant.trim_end_matches(')');
    let context = xkb::Context::new(xkb::CONTEXT_NO_FLAGS);
    let keymap = xkb::Keymap::new_from_names(
        &context,
        "evdev",
        "pc105",
        name,
        variant,
        None,
        xkb::KEYMAP_COMPILE_NO_FLAGS,
    )?;
    let shift = 1 << keymap.mod_get_index(xkb::MOD_NAME_SHIFT);
    let plain = xkb::State::new(&keymap);
    let mut shifted = xkb::State::new(&keymap);
    shifted.update_mask(shift, 0, 0, 0, 0, 0);
    let rows: Vec<Value> = ROWS
        .iter()
        .map(|row| {
            let keys: Vec<Value> = row
                .clone()
                .filter_map(|code| {
                    let key = xkb::Keycode::new(code);
                    let text = plain.key_get_utf8(key);
                    let printable = !text.trim().is_empty() && !text.chars().any(char::is_control);
                    printable.then(|| {
                        let upper = shifted.key_get_utf8(key);
                        json!({
                            "text": text,
                            "shifted": if upper.is_empty() { text.clone() } else { upper },
                            "code": code,
                            "sym": plain.key_get_one_sym(key).raw(),
                            "shiftedSym": shifted.key_get_one_sym(key).raw(),
                        })
                    })
                })
                .collect();
            Value::Array(keys)
        })
        .collect();
    Some(Value::Array(rows))
}

/// What Fcitx5 calls on the keyboard: what the input method composes.
struct Keyboard;

#[zbus::interface(name = "org.fcitx.Fcitx5.VirtualKeyboard1")]
impl Keyboard {
    fn show_virtual_keyboard(&self) {}

    fn hide_virtual_keyboard(&self) {}

    fn update_preedit_caret(&self, caret: i32) {
        tell(&json!({"caret": caret}));
    }

    fn update_preedit_area(&self, text: String) {
        tell(&json!({"preedit": text}));
    }

    fn update_candidate_area(&self, candidates: Vec<String>, prev: bool, next: bool, _page: i32, cursor: i32) {
        tell(&json!({"candidates": candidates, "hasPrev": prev, "hasNext": next, "cursor": cursor}));
    }

    #[zbus(name = "NotifyIMActivated")]
    fn notify_im_activated(&self, _name: String) {}

    #[zbus(name = "NotifyIMDeactivated")]
    fn notify_im_deactivated(&self, _name: String) {}

    #[zbus(name = "NotifyIMListChanged")]
    fn notify_im_list_changed(&self) {}
}

/// Becomes Fcitx5's on-screen keyboard on the session bus, if there is one.
async fn serve() -> zbus::Result<zbus::Connection> {
    let bus = zbus::connection::Builder::session()
        .serve_at(PATH, Keyboard)
        .method_timeout(Duration::from_secs(1))
        .build()
        .await?;
    bus.request_name_with_flags(NAME, RequestNameFlags::REPLACE_EXISTING)
        .await?;
    Ok(bus)
}

/// What the keyboard asks of Fcitx5; a command it cannot read does nothing.
async fn command(bus: &zbus::Connection, words: &[&str]) {
    async fn call<B>(bus: &zbus::Connection, [name, path, interface]: [&str; 3], method: &str, body: &B)
    where
        B: serde::Serialize + zbus::zvariant::DynamicType,
    {
        let _ = bus.call_method(Some(name), path, Some(interface), method, body).await;
    }
    match words {
        ["key", sym, code, state, ..] => {
            let (Ok(sym), Ok(code), Ok(state)) = (sym.parse::<u32>(), code.parse::<u32>(), state.parse::<u32>()) else {
                return;
            };
            for release in [false, true] {
                call(bus, BACKEND, "ProcessKeyEvent", &(sym, code, state, release, 0u32)).await;
            }
        }
        ["select", index, ..] => {
            if let Ok(index) = index.parse::<i32>() {
                call(bus, BACKEND, "SelectCandidate", &(index,)).await;
            }
        }
        ["prev", ..] => call(bus, BACKEND, "PrevPage", &()).await,
        ["next", ..] => call(bus, BACKEND, "NextPage", &()).await,
        ["show", ..] => call(bus, FCITX, "ShowVirtualKeyboard", &()).await,
        ["hide", ..] => call(bus, FCITX, "HideVirtualKeyboard", &()).await,
        _ => {}
    }
}

fn main() {
    let bus = zbus::block_on(serve()).ok();
    for line in std::io::stdin().lock().lines() {
        let Ok(line) = line else { break };
        let words: Vec<&str> = line.split_whitespace().collect();
        match (words.as_slice(), &bus) {
            (["layout", layout], _) => {
                if let Some(rows) = keycaps(layout) {
                    tell(&json!({"rows": rows}));
                }
            }
            (words, Some(bus)) if !words.is_empty() => zbus::block_on(command(bus, words)),
            _ => {}
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keycaps_follow_the_layout() {
        let rows = keycaps("us").unwrap();
        assert_eq!(
            rows[0][0],
            json!({"text": "q", "shifted": "Q", "code": 24, "sym": 0x71, "shiftedSym": 0x51})
        );
        assert_eq!(keycaps("fr(azerty)").unwrap()[0][0]["text"], "a");
        let rows = keycaps("ru").unwrap();
        assert_eq!(
            (&rows[0][0]["text"], &rows[0][0]["shifted"]),
            (&json!("й"), &json!("Й"))
        );
        assert!(keycaps("nowhere").is_none());
    }
}
