//! The lines an extension writes, and what of them reaches the shell. Each
//! line is one JSON object with one key: `hello`, `item`, `panel`,
//! `settings`, `notify`, or `remove` (README.md). What it says is checked
//! against what each may have, strings are cut to their length, pictures must
//! be its own, and what the shell gets is made anew from what passed, so
//! nothing else reaches it. An item, a panel, or its settings replace what it
//! said of them before: its state.

use serde_json::{Map, Value, json};
use std::path::Path;

/// The version of these lines, which an extension says first.
pub const API: u64 = 1;
/// The longest line read; a longer one is dropped.
pub const MAX_LINE: usize = 64 * 1024;
const MAX_ITEMS: usize = 4;
const MAX_ROWS: usize = 50;
const MAX_OPTIONS: usize = 100;
const MAX_ENTRIES: usize = 200;
const MAX_PICTURE: u64 = 1024 * 1024;

/// One line, as it may be.
#[derive(Debug, PartialEq)]
pub enum Message {
    Hello(u64),
    Item(Value),
    Panel(Value),
    Settings(Value),
    Notify {
        summary: String,
        body: String,
    },
    Remove {
        item: Option<String>,
        panel: Option<String>,
    },
}

/// Where an extension's own files are, for its pictures: its folder, and its
/// data folder, which it writes.
pub struct Places<'a> {
    pub folder: &'a Path,
    pub data: &'a Path,
}

type Fields = Map<String, Value>;

fn object<'a>(value: &'a Value, what: &str) -> Result<&'a Fields, String> {
    value.as_object().ok_or_else(|| format!("{what} is not an object"))
}

fn only(fields: &Fields, allowed: &[&str], what: &str) -> Result<(), String> {
    match fields.keys().find(|key| !allowed.contains(&key.as_str())) {
        Some(key) => Err(format!("{what} has no key \"{key}\"")),
        None => Ok(()),
    }
}

/// A string cut to `max` characters, or None when it is not there.
fn text(fields: &Fields, key: &str, max: usize) -> Result<Option<String>, String> {
    match fields.get(key) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::String(s)) => Ok(Some(s.chars().take(max).collect())),
        Some(_) => Err(format!("\"{key}\" is not a string")),
    }
}

/// A name that the shell keeps it by: letters, digits, '.', '_', or '-'.
fn name(fields: &Fields, key: &str) -> Result<String, String> {
    let value = text(fields, key, 65)?.ok_or_else(|| format!("\"{key}\" is missing"))?;
    let fine =
        !value.is_empty() && value.len() <= 64 && value.chars().all(|c| c.is_ascii_alphanumeric() || "._-".contains(c));
    if fine {
        Ok(value)
    } else {
        Err(format!("\"{key}\" is not a name: {value}"))
    }
}

fn fraction(fields: &Fields, key: &str) -> Result<f64, String> {
    match fields.get(key).and_then(Value::as_f64) {
        Some(n) if (0.0..=1.0).contains(&n) => Ok(n),
        _ => Err(format!("\"{key}\" is not a number from 0 to 1")),
    }
}

fn flag(fields: &Fields, key: &str) -> Result<bool, String> {
    match fields.get(key) {
        None => Ok(false),
        Some(Value::Bool(b)) => Ok(*b),
        Some(_) => Err(format!("\"{key}\" is not true or false")),
    }
}

/// An icon: a name from the icon theme, such as "weather-clear", or a
/// picture of its own, a PNG or SVG file in its folder or its data folder,
/// as a file:// URL; anything else is refused.
pub fn picture(places: &Places, value: &str) -> Result<String, String> {
    if !value.contains('/') && !value.ends_with(".png") && !value.ends_with(".svg") {
        let fine = !value.is_empty()
            && value.len() <= 64
            && value.chars().all(|c| c.is_ascii_alphanumeric() || "-_.".contains(c));
        return if fine {
            Ok(value.to_string())
        } else {
            Err(format!("not an icon's name: {value}"))
        };
    }
    if !(value.ends_with(".png") || value.ends_with(".svg")) {
        return Err(format!("not a PNG or SVG: {value}"));
    }
    for root in [places.data, places.folder] {
        let (Ok(root), Ok(path)) = (root.canonicalize(), root.join(value).canonicalize()) else {
            continue;
        };
        if !path.starts_with(&root) {
            return Err(format!("not its own: {value}"));
        }
        let size = path.metadata().map(|m| m.len()).unwrap_or(u64::MAX);
        if size > MAX_PICTURE {
            return Err(format!("larger than 1 MiB: {value}"));
        }
        return Ok(format!("file://{}", path.display()));
    }
    Err(format!("no such picture: {value}"))
}

fn row(places: &Places, value: &Value) -> Result<Value, String> {
    let fields = object(value, "a row")?;
    let kind = text(fields, "kind", 16)?.ok_or("a row has no \"kind\"")?;
    let allowed: &[&str] = match kind.as_str() {
        "value" => &["value"],
        "info" => &[],
        "toggle" => &["id", "on"],
        "choice" | "select" => &["id", "options", "selected"],
        "slider" => &["id", "value"],
        "button" => &["id", "action"],
        "progress" => &["value"],
        "image" => &["picture"],
        "list" => &["id", "entries"],
        other => return Err(format!("no kind of row \"{other}\"")),
    };
    let mut keys = vec!["kind", "label", "detail"];
    keys.extend_from_slice(allowed);
    only(fields, &keys, &format!("a {kind} row"))?;
    let mut out = json!({
        "kind": kind,
        "label": text(fields, "label", 64)?.unwrap_or_default(),
        "detail": text(fields, "detail", 512)?.unwrap_or_default(),
    });
    let out_fields = out.as_object_mut().expect("an object");
    if allowed.contains(&"id") {
        out_fields.insert("id".into(), name(fields, "id")?.into());
    }
    match kind.as_str() {
        "value" => {
            out_fields.insert("value".into(), text(fields, "value", 64)?.unwrap_or_default().into());
        }
        "toggle" => {
            out_fields.insert("on".into(), flag(fields, "on")?.into());
        }
        "choice" | "select" => {
            let options = fields
                .get("options")
                .and_then(Value::as_array)
                .ok_or("\"options\" is not a list")?;
            let options: Vec<Value> = options
                .iter()
                .take(MAX_OPTIONS)
                .map(|o| match o {
                    Value::String(s) => Ok(Value::from(s.chars().take(64).collect::<String>())),
                    _ => Err("an option is not a string".to_string()),
                })
                .collect::<Result<_, _>>()?;
            out_fields.insert("options".into(), options.into());
            out_fields.insert(
                "selected".into(),
                text(fields, "selected", 64)?.unwrap_or_default().into(),
            );
        }
        "slider" | "progress" => {
            out_fields.insert("value".into(), fraction(fields, "value")?.into());
        }
        "button" => {
            out_fields.insert(
                "action".into(),
                text(fields, "action", 32)?.unwrap_or_else(|| "Open".into()).into(),
            );
        }
        "image" => {
            let path = text(fields, "picture", 256)?.ok_or("an image row has no \"picture\"")?;
            out_fields.insert("picture".into(), picture(places, &path)?.into());
        }
        "list" => {
            let entries = fields
                .get("entries")
                .and_then(Value::as_array)
                .ok_or("\"entries\" is not a list")?;
            let entries: Vec<Value> = entries
                .iter()
                .take(MAX_ENTRIES)
                .map(|entry| {
                    let e = object(entry, "an entry")?;
                    only(e, &["id", "label", "detail", "icon"], "an entry")?;
                    let icon = text(e, "icon", 256)?
                        .filter(|i| !i.is_empty())
                        .map(|i| picture(places, &i))
                        .transpose()?;
                    Ok(json!({
                        "id": name(e, "id")?,
                        "label": text(e, "label", 64)?.unwrap_or_default(),
                        "detail": text(e, "detail", 256)?.unwrap_or_default(),
                        "icon": icon.unwrap_or_default(),
                    }))
                })
                .collect::<Result<_, String>>()?;
            out_fields.insert("entries".into(), entries.into());
        }
        _ => {}
    }
    Ok(out)
}

fn rows(places: &Places, fields: &Fields) -> Result<Value, String> {
    let rows = fields
        .get("rows")
        .and_then(Value::as_array)
        .ok_or("\"rows\" is not a list")?;
    if rows.len() > MAX_ROWS {
        return Err(format!("more than {MAX_ROWS} rows"));
    }
    Ok(Value::Array(
        rows.iter().map(|r| row(places, r)).collect::<Result<_, _>>()?,
    ))
}

fn item(places: &Places, fields: &Fields) -> Result<Value, String> {
    only(
        fields,
        &["id", "label", "icon", "tooltip", "badge", "place", "panel"],
        "an item",
    )?;
    let mut out = json!({
        "id": name(fields, "id")?,
        "label": text(fields, "label", 64)?.unwrap_or_default(),
        "tooltip": text(fields, "tooltip", 256)?.unwrap_or_default(),
        "badge": text(fields, "badge", 8)?.unwrap_or_default(),
        "icon": text(fields, "icon", 256)?.filter(|i| !i.is_empty())
        .map(|i| picture(places, &i)).transpose()?.unwrap_or_default(),
    });
    if fields.contains_key("panel") {
        out["panel"] = name(fields, "panel")?.into();
    }
    if let Some(place) = fields.get("place") {
        let p = object(place, "a place")?;
        only(p, &["bar", "align", "order", "size"], "a place")?;
        let mut kept = Map::new();
        if p.contains_key("bar") {
            kept.insert("bar".into(), name(p, "bar")?.into());
        }
        if let Some(align) = text(p, "align", 8)? {
            if !["start", "center", "end"].contains(&align.as_str()) {
                return Err(format!("no place to align at \"{align}\""));
            }
            kept.insert("align".into(), align.into());
        }
        if let Some(order) = p.get("order") {
            kept.insert(
                "order".into(),
                order.as_f64().ok_or("\"order\" is not a number")?.into(),
            );
        }
        if let Some(size) = text(p, "size", 8)? {
            if !["full", "half"].contains(&size.as_str()) {
                return Err(format!("no size \"{size}\""));
            }
            kept.insert("size".into(), size.into());
        }
        out["place"] = Value::Object(kept);
    }
    Ok(out)
}

/// One line: what it says, made anew from what passed, or why it does not.
pub fn parse(line: &str, places: &Places) -> Result<Message, String> {
    let value: Value = serde_json::from_str(line).map_err(|e| format!("not JSON: {e}"))?;
    let message = object(&value, "a line")?;
    if message.len() != 1 {
        return Err("a line says one thing".into());
    }
    let (key, body) = message.iter().next().expect("one key");
    let fields = object(body, key)?;
    match key.as_str() {
        "hello" => {
            only(fields, &["api"], "hello")?;
            Ok(Message::Hello(
                fields
                    .get("api")
                    .and_then(Value::as_u64)
                    .ok_or("hello has no \"api\"")?,
            ))
        }
        "item" => Ok(Message::Item(item(places, fields)?)),
        "panel" => {
            only(fields, &["id", "rows"], "a panel")?;
            Ok(Message::Panel(
                json!({ "id": name(fields, "id")?, "rows": rows(places, fields)? }),
            ))
        }
        "settings" => {
            only(fields, &["rows"], "settings")?;
            Ok(Message::Settings(rows(places, fields)?))
        }
        "notify" => {
            only(fields, &["summary", "body"], "a notification")?;
            Ok(Message::Notify {
                summary: text(fields, "summary", 128)?.ok_or("a notification has no \"summary\"")?,
                body: text(fields, "body", 512)?.unwrap_or_default(),
            })
        }
        "remove" => {
            only(fields, &["item", "panel"], "remove")?;
            let item = if fields.contains_key("item") {
                Some(name(fields, "item")?)
            } else {
                None
            };
            let panel = if fields.contains_key("panel") {
                Some(name(fields, "panel")?)
            } else {
                None
            };
            Ok(Message::Remove { item, panel })
        }
        other => Err(format!("no such line: \"{other}\"")),
    }
}

/// What an extension shows: its items, its panels, and its settings, each as
/// it last said them.
#[derive(Default, Debug)]
pub struct State {
    items: Map<String, Value>,
    panels: Map<String, Value>,
    settings: Value,
}

impl State {
    /// Takes in what it said; an item past the fourth is refused.
    pub fn apply(&mut self, message: Message) -> Result<(), String> {
        match message {
            Message::Item(item) => {
                let id = item["id"].as_str().unwrap_or_default().to_string();
                if !self.items.contains_key(&id) && self.items.len() >= MAX_ITEMS {
                    return Err(format!("more than {MAX_ITEMS} items"));
                }
                self.items.insert(id, item);
            }
            Message::Panel(panel) => {
                let id = panel["id"].as_str().unwrap_or_default().to_string();
                if !self.panels.contains_key(&id) && self.panels.len() >= MAX_ITEMS {
                    return Err(format!("more than {MAX_ITEMS} panels"));
                }
                self.panels.insert(id, panel);
            }
            Message::Settings(rows) => self.settings = rows,
            Message::Remove { item, panel } => {
                if let Some(id) = item {
                    self.items.remove(&id);
                }
                if let Some(id) = panel {
                    self.panels.remove(&id);
                }
            }
            Message::Hello(_) | Message::Notify { .. } => {}
        }
        Ok(())
    }

    /// The line for the shell.
    pub fn to_json(&self, id: &str, name: &str) -> Value {
        json!({ "state": {
            "id": id,
            "name": name,
            "items": Value::Object(self.items.clone()),
            "panels": Value::Object(self.panels.clone()),
            "settings": if self.settings.is_null() { json!([]) } else { self.settings.clone() },
        } })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    fn places(root: &Path) -> (std::path::PathBuf, std::path::PathBuf) {
        let folder = root.join("folder");
        let data = root.join("data");
        fs::create_dir_all(&folder).unwrap();
        fs::create_dir_all(&data).unwrap();
        (folder, data)
    }

    fn temp(name: &str) -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!("extension-host-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn an_item_is_made_anew_from_what_passed() {
        let root = temp("item");
        let (folder, data) = places(&root);
        let p = Places {
            folder: &folder,
            data: &data,
        };
        let message = parse(r#"{"item": {"id": "now", "label": "18°", "icon": "weather-clear", "place": {"bar": "system", "align": "end"}}}"#, &p).unwrap();
        let Message::Item(item) = message else {
            panic!("not an item")
        };
        assert_eq!(item["id"], "now");
        assert_eq!(item["icon"], "weather-clear");
        assert_eq!(item["place"], json!({"bar": "system", "align": "end"}));
        assert_eq!(item["badge"], "");
    }

    #[test]
    fn what_is_not_in_the_schema_is_refused() {
        let root = temp("schema");
        let (folder, data) = places(&root);
        let p = Places {
            folder: &folder,
            data: &data,
        };
        assert!(parse(r#"{"item": {"id": "x", "script": "evil"}}"#, &p).is_err());
        assert!(
            parse(
                r#"{"panel": {"id": "x", "rows": [{"kind": "password", "id": "p"}]}}"#,
                &p
            )
            .is_err()
        );
        assert!(parse(r#"{"item": {"id": "x"}, "panel": {"id": "y", "rows": []}}"#, &p).is_err());
        assert!(parse(r#"{"surface": {}}"#, &p).is_err());
        assert!(parse("not json", &p).is_err());
    }

    #[test]
    fn strings_are_cut_to_their_length() {
        let root = temp("cut");
        let (folder, data) = places(&root);
        let p = Places {
            folder: &folder,
            data: &data,
        };
        let long = "x".repeat(500);
        let Message::Item(item) = parse(&format!(r#"{{"item": {{"id": "a", "label": "{long}"}}}}"#), &p).unwrap()
        else {
            panic!()
        };
        assert_eq!(item["label"].as_str().unwrap().len(), 64);
    }

    #[test]
    fn a_picture_must_be_its_own() {
        let root = temp("picture");
        let (folder, data) = places(&root);
        fs::write(folder.join("icon.png"), b"png").unwrap();
        fs::write(root.join("secret.png"), b"png").unwrap();
        let p = Places {
            folder: &folder,
            data: &data,
        };
        assert_eq!(
            picture(&p, "icon.png").unwrap(),
            format!("file://{}", folder.join("icon.png").canonicalize().unwrap().display())
        );
        assert!(picture(&p, "../secret.png").is_err());
        assert!(picture(&p, "/etc/passwd").is_err());
        assert!(picture(&p, "missing.svg").is_err());
    }

    #[test]
    fn a_fifth_item_is_refused_and_a_remove_takes_one_away() {
        let mut state = State::default();
        for n in 0..4 {
            state.apply(Message::Item(json!({"id": format!("i{n}")}))).unwrap();
        }
        assert!(state.apply(Message::Item(json!({"id": "i4"}))).is_err());
        state
            .apply(Message::Item(json!({"id": "i0", "label": "again"})))
            .unwrap();
        state
            .apply(Message::Remove {
                item: Some("i1".into()),
                panel: None,
            })
            .unwrap();
        let line = state.to_json("org.example.a", "A");
        assert_eq!(line["state"]["items"].as_object().unwrap().len(), 3);
        assert_eq!(line["state"]["items"]["i0"]["label"], "again");
    }

    #[test]
    fn rows_of_every_kind_pass_and_a_list_entry_is_checked() {
        let root = temp("rows");
        let (folder, data) = places(&root);
        let p = Places {
            folder: &folder,
            data: &data,
        };
        let line = r#"{"panel": {"id": "details", "rows": [
            {"kind": "value", "label": "Wind", "value": "12 km/h"},
            {"kind": "toggle", "id": "alerts", "on": true},
            {"kind": "choice", "id": "units", "options": ["C", "F"], "selected": "C"},
            {"kind": "slider", "id": "volume", "value": 0.5},
            {"kind": "button", "id": "refresh"},
            {"kind": "progress", "value": 0.25},
            {"kind": "list", "id": "cities", "entries": [{"id": "waw", "label": "Warsaw"}]}]}}"#;
        let Message::Panel(panel) = parse(line, &p).unwrap() else {
            panic!()
        };
        assert_eq!(panel["rows"].as_array().unwrap().len(), 7);
        assert_eq!(panel["rows"][4]["action"], "Open");
        assert!(
            parse(
                r#"{"panel": {"id": "p", "rows": [{"kind": "slider", "id": "s", "value": 3}]}}"#,
                &p
            )
            .is_err()
        );
        assert!(parse(r#"{"panel": {"id": "p", "rows": [{"kind": "list", "id": "l", "entries": [{"id": "x", "run": "rm"}]}]}}"#, &p).is_err());
    }
}
