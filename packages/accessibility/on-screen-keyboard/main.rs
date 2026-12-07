// The on-screen keyboard's helper, which runs while the keyboard shows
// (shell/OnScreenKeyboard.qml), between it on standard input and output, one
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
// Fcitx5's calls come on GLib's loop, on the main thread; the keyboard's lines
// on a thread of their own. It ends with its standard input.

use std::io::{BufRead, Write};

use gio::prelude::*;
use glib::Variant;
use serde_json::{Value, json};
use xkbcommon::xkb;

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
const INTERFACE: &str = r#"<node><interface name="org.fcitx.Fcitx5.VirtualKeyboard1">
  <method name="ShowVirtualKeyboard"/>
  <method name="HideVirtualKeyboard"/>
  <method name="UpdatePreeditCaret"><arg type="i" direction="in"/></method>
  <method name="UpdatePreeditArea"><arg type="s" direction="in"/></method>
  <method name="UpdateCandidateArea">
    <arg type="as" direction="in"/><arg type="b" direction="in"/><arg type="b" direction="in"/>
    <arg type="i" direction="in"/><arg type="i" direction="in"/>
  </method>
  <method name="NotifyIMActivated"><arg type="s" direction="in"/></method>
  <method name="NotifyIMDeactivated"><arg type="s" direction="in"/></method>
  <method name="NotifyIMListChanged"/>
</interface></node>"#;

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

/// One JSON line to the keyboard.
fn tell(message: Value) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{message}").and_then(|_| out.flush());
}

/// What Fcitx5 calls on the keyboard.
fn called(method: &str, args: &Variant) {
    let told = match method {
        "UpdatePreeditArea" => args.get::<(String,)>().map(|(text,)| json!({"preedit": text})),
        "UpdatePreeditCaret" => args.get::<(i32,)>().map(|(caret,)| json!({"caret": caret})),
        "UpdateCandidateArea" => args
            .get::<(Vec<String>, bool, bool, i32, i32)>()
            .map(|(candidates, prev, next, _page, cursor)| {
                json!({"candidates": candidates, "hasPrev": prev, "hasNext": next, "cursor": cursor})
            }),
        _ => None,
    };
    if let Some(told) = told {
        tell(told);
    }
}

/// Becomes Fcitx5's on-screen keyboard on the session bus, if there is one.
fn serve(bus: &gio::DBusConnection) -> Option<gio::OwnerId> {
    let node = gio::DBusNodeInfo::for_xml(INTERFACE).ok()?;
    let interface = node.lookup_interface(&format!("{NAME}1"))?;
    bus.register_object(PATH, &interface)
        .method_call(|_, _, _, _, method, args, invocation| {
            called(method, &args);
            invocation.return_value(None);
        })
        .build()
        .ok()?;
    Some(gio::bus_own_name_on_connection(
        bus,
        NAME,
        gio::BusNameOwnerFlags::REPLACE,
        |_, _| {},
        |_, _| {},
    ))
}

/// What the keyboard asks of Fcitx5; a command it cannot read does nothing.
fn command(bus: &gio::DBusConnection, words: &[&str]) {
    let call = |[name, path, interface]: [&str; 3], method: &str, args: Option<Variant>| {
        let _ = bus.call_sync(
            Some(name),
            path,
            interface,
            method,
            args.as_ref(),
            None,
            gio::DBusCallFlags::NONE,
            1000,
            gio::Cancellable::NONE,
        );
    };
    match words {
        ["key", sym, code, state, ..] => {
            let (Ok(sym), Ok(code), Ok(state)) = (sym.parse::<u32>(), code.parse::<u32>(), state.parse::<u32>()) else {
                return;
            };
            for release in [false, true] {
                call(
                    BACKEND,
                    "ProcessKeyEvent",
                    Some((sym, code, state, release, 0u32).to_variant()),
                );
            }
        }
        ["select", index, ..] => {
            if let Ok(index) = index.parse::<i32>() {
                call(BACKEND, "SelectCandidate", Some((index,).to_variant()));
            }
        }
        ["prev", ..] => call(BACKEND, "PrevPage", None),
        ["next", ..] => call(BACKEND, "NextPage", None),
        ["show", ..] => call(FCITX, "ShowVirtualKeyboard", None),
        ["hide", ..] => call(FCITX, "HideVirtualKeyboard", None),
        _ => {}
    }
}

fn main() {
    let bus = gio::bus_get_sync(gio::BusType::Session, gio::Cancellable::NONE).ok();
    let _owner = bus.as_ref().and_then(serve);
    std::thread::spawn(move || {
        for line in std::io::stdin().lock().lines() {
            let Ok(line) = line else { break };
            let words: Vec<&str> = line.split_whitespace().collect();
            match (words.as_slice(), &bus) {
                (["layout", layout], _) => {
                    if let Some(rows) = keycaps(layout) {
                        tell(json!({"rows": rows}));
                    }
                }
                (words, Some(bus)) if !words.is_empty() => command(bus, words),
                _ => {}
            }
        }
        std::process::exit(0);
    });
    glib::MainLoop::new(None, false).run();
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
