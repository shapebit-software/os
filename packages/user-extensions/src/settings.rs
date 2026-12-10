//! Which user extensions are on, and what the person gave each, from
//! ~/.config/shapebit/extensions.json, which the shell and shapebit-extensions
//! write: `on`, a list of ids, and `granted`, each id's permissions by name.
//! The host only reads it, but for turning off one that keeps failing.

use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::path::Path;

#[derive(Default, Debug, PartialEq)]
pub struct Settings {
    pub on: Vec<String>,
    pub granted: BTreeMap<String, Vec<String>>,
}

fn strings(value: Option<&Value>) -> Vec<String> {
    value
        .and_then(Value::as_array)
        .map(|a| a.iter().filter_map(|v| v.as_str().map(String::from)).collect())
        .unwrap_or_default()
}

pub fn parse(text: &str) -> Settings {
    let value: Value = serde_json::from_str(text).unwrap_or(Value::Null);
    let granted = value
        .get("granted")
        .and_then(Value::as_object)
        .map(|g| g.iter().map(|(id, names)| (id.clone(), strings(Some(names)))).collect())
        .unwrap_or_default();
    Settings {
        on: strings(value.get("on")),
        granted,
    }
}

pub fn read(path: &Path) -> Settings {
    std::fs::read_to_string(path)
        .map(|text| parse(&text))
        .unwrap_or_default()
}

/// Turns an extension off, keeping all else in the file.
pub fn turn_off(path: &Path, id: &str) -> std::io::Result<()> {
    let mut value: Value = std::fs::read_to_string(path)
        .ok()
        .and_then(|t| serde_json::from_str(&t).ok())
        .unwrap_or(json!({}));
    let on: Vec<Value> = strings(value.get("on"))
        .into_iter()
        .filter(|i| i != id)
        .map(Value::from)
        .collect();
    value["on"] = Value::Array(on);
    std::fs::write(path, serde_json::to_string_pretty(&value)? + "\n")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn it_reads_what_is_on_and_what_was_given() {
        let s = parse(r#"{"off": ["tray"], "on": ["org.example.a"], "granted": {"org.example.a": ["network"]}}"#);
        assert_eq!(s.on, ["org.example.a"]);
        assert_eq!(s.granted["org.example.a"], ["network"]);
        assert_eq!(parse("not json"), Settings::default());
    }

    #[test]
    fn turning_one_off_keeps_the_rest() {
        let path = std::env::temp_dir().join(format!("extensions-{}.json", std::process::id()));
        std::fs::write(&path, r#"{"off": ["tray"], "on": ["org.example.a", "org.example.b"]}"#).unwrap();
        turn_off(&path, "org.example.a").unwrap();
        let value: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
        assert_eq!(value, json!({"off": ["tray"], "on": ["org.example.b"]}));
        std::fs::remove_file(path).unwrap();
    }
}
