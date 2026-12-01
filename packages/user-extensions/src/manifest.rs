//! An extension's manifest.json: who it is, what it runs, and what it asks
//! for (README.md). Its id has a dot, so that it never takes a built-in
//! extension's name, and is its folder's; it runs a program in its folder.

use serde_json::Value;
use std::path::{Path, PathBuf};

/// The person's folders an extension may ask for.
const FOLDERS: [&str; 6] = ["Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos"];

/// What an extension may be given, beyond its own folders.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Permission {
    /// The network.
    Network,
    /// A window of its own, on the display.
    Window,
    /// One of the person's folders, to read, or to write too.
    Files { folder: String, write: bool },
}

impl Permission {
    /// As extensions.json keeps it, and as the person is asked: "network",
    /// "window", or "files:Documents", with ":rw" to write too.
    pub fn name(&self) -> String {
        match self {
            Permission::Network => "network".into(),
            Permission::Window => "window".into(),
            Permission::Files { folder, write } => format!("files:{folder}{}", if *write { ":rw" } else { "" }),
        }
    }
}

#[derive(Clone, Debug, PartialEq)]
pub struct Manifest {
    pub id: String,
    pub name: String,
    pub version: String,
    /// Its folder, and the program it runs there.
    pub folder: PathBuf,
    pub exec: PathBuf,
    pub permissions: Vec<Permission>,
}

fn string(fields: &serde_json::Map<String, Value>, key: &str) -> Result<String, String> {
    match fields.get(key) {
        Some(Value::String(s)) if !s.is_empty() && s.len() <= 64 => Ok(s.clone()),
        _ => Err(format!("\"{key}\" is not a short string")),
    }
}

/// Whether an id is an extension's: lower-case letters, digits, '.' and
/// '-', with a dot, as "org.example.weather".
pub fn is_id(id: &str) -> bool {
    id.contains('.')
        && !id.starts_with('.')
        && id.len() <= 64
        && id
            .chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '.' || c == '-')
}

/// The manifest of the extension in `folder`, which is named for its id.
pub fn parse(text: &str, folder: &Path) -> Result<Manifest, String> {
    let value: Value = serde_json::from_str(text).map_err(|e| format!("manifest.json is not JSON: {e}"))?;
    let fields = value.as_object().ok_or("manifest.json is not an object")?;
    if let Some(key) = fields
        .keys()
        .find(|k| !["id", "name", "version", "api", "exec", "permissions"].contains(&k.as_str()))
    {
        return Err(format!("manifest.json has no key \"{key}\""));
    }
    let id = string(fields, "id")?;
    if !is_id(&id) {
        return Err(format!("\"{id}\" is not an extension's id: lower-case, with a dot"));
    }
    if folder.file_name().and_then(|n| n.to_str()) != Some(id.as_str()) {
        return Err(format!("its folder is not named {id}"));
    }
    if fields.get("api").and_then(Value::as_u64) != Some(crate::protocol::API) {
        return Err(format!("it is written for another API than {}", crate::protocol::API));
    }
    let exec = string(fields, "exec")?;
    let path = Path::new(&exec);
    if path.is_absolute() || path.components().any(|c| matches!(c, std::path::Component::ParentDir)) {
        return Err(format!("\"exec\" is not in its folder: {exec}"));
    }
    let mut permissions = Vec::new();
    if let Some(asked) = fields.get("permissions") {
        let asked = asked.as_object().ok_or("\"permissions\" is not an object")?;
        for (key, value) in asked {
            match (key.as_str(), value) {
                ("network", Value::Bool(true)) => permissions.push(Permission::Network),
                ("window", Value::Bool(true)) => permissions.push(Permission::Window),
                ("network" | "window", Value::Bool(false)) => {}
                ("files", Value::Array(list)) => {
                    for entry in list {
                        let entry = entry.as_str().ok_or("a folder in \"files\" is not a string")?;
                        let (folder, write) = match entry.strip_suffix(":rw") {
                            Some(folder) => (folder, true),
                            None => (entry.strip_suffix(":ro").unwrap_or(entry), false),
                        };
                        if !FOLDERS.contains(&folder) {
                            return Err(format!(
                                "no folder \"{folder}\" to ask for: only {}",
                                FOLDERS.join(", ")
                            ));
                        }
                        permissions.push(Permission::Files {
                            folder: folder.into(),
                            write,
                        });
                    }
                }
                _ => return Err(format!("no permission \"{key}\" of that kind")),
            }
        }
    }
    permissions.sort();
    permissions.dedup();
    Ok(Manifest {
        name: string(fields, "name")?,
        version: string(fields, "version")?,
        folder: folder.to_path_buf(),
        exec: folder.join(path),
        permissions,
        id,
    })
}

/// The manifest in a folder.
pub fn load(folder: &Path) -> Result<Manifest, String> {
    let text = std::fs::read_to_string(folder.join("manifest.json")).map_err(|e| format!("manifest.json: {e}"))?;
    parse(&text, folder)
}

#[cfg(test)]
mod tests {
    use super::*;

    const WEATHER: &str = r#"{"id": "org.example.weather", "name": "Weather", "version": "1.2", "api": 1,
        "exec": "weather.py", "permissions": {"network": true, "files": ["Documents", "Music:rw"]}}"#;

    #[test]
    fn a_manifest_says_who_it_is_and_what_it_asks_for() {
        let m = parse(WEATHER, Path::new("/x/org.example.weather")).unwrap();
        assert_eq!(m.exec, Path::new("/x/org.example.weather/weather.py"));
        let names: Vec<String> = m.permissions.iter().map(Permission::name).collect();
        assert_eq!(names, ["network", "files:Documents", "files:Music:rw"]);
    }

    #[test]
    fn an_id_has_a_dot_and_is_its_folders() {
        assert!(!is_id("clock"));
        assert!(is_id("org.example.weather"));
        assert!(parse(WEATHER, Path::new("/x/weather")).is_err());
        assert!(parse(&WEATHER.replace("org.example.weather", "clock"), Path::new("/x/clock")).is_err());
    }

    #[test]
    fn what_it_runs_is_in_its_folder() {
        let outside = WEATHER.replace("weather.py", "../../bin/sh");
        assert!(parse(&outside, Path::new("/x/org.example.weather")).is_err());
        assert!(
            parse(
                &WEATHER.replace("weather.py", "/bin/sh"),
                Path::new("/x/org.example.weather")
            )
            .is_err()
        );
    }

    #[test]
    fn only_known_permissions_and_folders_are_asked_for() {
        let folder = Path::new("/x/org.example.weather");
        assert!(parse(&WEATHER.replace("\"network\": true", "\"dbus\": true"), folder).is_err());
        assert!(parse(&WEATHER.replace("Documents", ".ssh"), folder).is_err());
        assert!(parse(&WEATHER.replace("\"api\": 1", "\"api\": 2"), folder).is_err());
    }
}
