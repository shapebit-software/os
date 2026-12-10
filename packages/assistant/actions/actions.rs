// What the assistant can do on the computer: typed actions, each with what
// it takes, a risk, and the commands the OS already ships; never a shell,
// never a command the model writes.
//
// Risks: "read" runs at once; "see" brings in what the screen or the web
// shows, and "change" is reversible: each runs once the person allowed its
// group, or applied it on its card; "confirm" asks on its card every time: it
// is destructive, privileged, or installs from the network. An action marked
// untrusted brings text from elsewhere, such as window titles or a web page,
// into the request; one marked outward sends what it is given out, as a web
// address does. Changes, and outward actions, after an untrusted one ask on
// their card (daemon/work.rs): the text may have asked for them.
//
// An action is prepared first: what it would do, for its card, such as which
// app "firefox" is; then run. A change returns how to undo it. What the shell
// owns, such as Do Not Disturb, it asks of the shell
// (shell-extension/Assistant.qml) through `qs ipc`.
//
// This file is the list of actions and what they share; the actions are in
// reading.rs, screen.rs, settings.rs, and apps.rs.

use std::path::PathBuf;
use std::time::Duration;

use serde_json::{Map, Value, json};

use crate::system::{self, RunError, env, fill};
use crate::translations::tr;

mod apps;
mod reading;
mod screen;
mod settings;

/// The groups a person allows at once, for actions that change something.
pub fn groups() -> Vec<(&'static str, String)> {
    vec![
        (
            "settings",
            tr("Change the volume, brightness, keyboard layout, and Do Not Disturb"),
        ),
        ("connections", tr("Turn Wi-Fi and Bluetooth on and off")),
        (
            "windows",
            tr("Open apps, move windows, take screenshots, and lock the screen"),
        ),
        (
            "screen",
            tr("See the screen: window titles, background apps, and pictures of workspaces"),
        ),
        (
            "web",
            tr(
                "Look things up on the web: read web pages and search Wikipedia; what is looked up leaves this computer",
            ),
        ),
    ]
}

pub const GROUPS: [&str; 5] = ["settings", "connections", "windows", "screen", "web"];

/// Why an action couldn't be done, for people and the model.
pub type Failed = String;

/// How a change is undone.
pub type Undo = Box<dyn FnOnce() -> Result<(), Failed> + Send>;

/// What doing an action returns: what the model is told, how to undo it,
/// and the pictures it took for the model.
pub struct Done {
    pub output: String,
    pub undo: Option<Undo>,
    pub images: Vec<String>,
}

impl Done {
    fn said(output: impl Into<String>) -> Self {
        Done {
            output: output.into(),
            undo: None,
            images: Vec::new(),
        }
    }

    fn undone(output: impl Into<String>, undo: impl FnOnce() -> Result<(), Failed> + Send + 'static) -> Self {
        Done {
            output: output.into(),
            undo: Some(Box::new(undo)),
            images: Vec::new(),
        }
    }
}

/// A prepared action: its title and detail for the card, the options it
/// sets for the model's later answers, and what doing it does.
pub struct Plan {
    pub title: String,
    pub detail: String,
    pub options: Map<String, Value>,
    pub run: Box<dyn FnOnce() -> Result<Done, Failed> + Send>,
}

impl Plan {
    fn new(title: String, run: impl FnOnce() -> Result<Done, Failed> + Send + 'static) -> Self {
        Plan {
            title,
            detail: String::new(),
            options: Map::new(),
            run: Box::new(run),
        }
    }

    fn detail(mut self, detail: impl Into<String>) -> Self {
        self.detail = detail.into();
        self
    }
}

/// What actions reach: the shell, which the assistant learns of when it
/// connects; whether the model reads pictures, and where pictures for it go.
#[derive(Clone)]
pub struct Context {
    pub shell_pid: Option<String>,
    pub sees: bool,
    pub shots: PathBuf,
}

impl Context {
    pub fn new() -> Self {
        Context {
            shell_pid: None,
            sees: false,
            shots: system::runtime().join("assistant").join("screen"),
        }
    }

    fn shell(&self, function: &str, args: &[&str]) -> Result<String, Failed> {
        let Some(pid) = &self.shell_pid else {
            return Err(tr("The desktop isn't running."));
        };
        let qs = env("ASSISTANT_QS").unwrap_or_else(|| "qs".into());
        let mut command = vec![qs.as_str(), "ipc", "--pid", pid, "call", "assistant", function];
        command.extend_from_slice(args);
        Ok(run(&command, 20)?.trim().to_string())
    }
}

/// A command's output; or Failed, with the last line of what it said.
fn run(command: &[&str], timeout: u64) -> Result<String, Failed> {
    match system::run(command, None, Duration::from_secs(timeout)) {
        Err(RunError::Missing) => Err(fill(
            &tr("{program} isn't available on this computer."),
            &[("program", command[0])],
        )),
        Err(RunError::Late) => Err(fill(
            &tr("{program} didn't answer in time."),
            &[("program", command[0])],
        )),
        Err(RunError::Other(error)) => Err(error.to_string()),
        Ok(done) if done.success => Ok(done.stdout),
        Ok(done) => {
            let said = if done.stderr.is_empty() {
                &done.stdout
            } else {
                &done.stderr
            };
            Err(said
                .trim()
                .lines()
                .last()
                .map(str::to_string)
                .unwrap_or_else(|| format!("{} failed.", command[0])))
        }
    }
}

pub struct Action {
    pub name: &'static str,
    pub description: &'static str,
    pub risk: &'static str,
    pub group: Option<&'static str>,
    pub untrusted: bool,
    pub outward: bool,
    params: fn() -> Value,
    prepare: fn(&Context, &Map<String, Value>) -> Result<Plan, Failed>,
}

impl Action {
    pub fn schema(&self) -> Value {
        let params = (self.params)();
        let required: Vec<&String> = params.as_object().map(|p| p.keys().collect()).unwrap_or_default();
        json!({"type": "function", "function": {"name": self.name, "description": self.description,
               "parameters": {"type": "object", "properties": params, "required": required}}})
    }

    pub fn prepare(&self, context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
        (self.prepare)(context, arguments)
    }

    /// The arguments, as the schema says, or Failed.
    pub fn check(&self, args: &Value) -> Result<Map<String, Value>, Failed> {
        let Some(args) = args.as_object() else {
            return Err(tr("The arguments must be an object."));
        };
        let mut clean = Map::new();
        for (key, spec) in (self.params)().as_object().into_iter().flatten() {
            let Some(value) = args.get(key) else {
                return Err(fill(&tr("{key} is missing."), &[("key", key)]));
            };
            let kind = spec["type"].as_str().unwrap_or("string");
            let mut value = value.clone();
            if kind == "integer" {
                if let Some(f) = value.as_f64().filter(|f| value.is_f64() && f.fract() == 0.0) {
                    value = json!(f as i64);
                }
                if let Some(text) = value.as_str() {
                    let digits = text.trim().trim_start_matches('-');
                    if !digits.is_empty() && digits.chars().all(|c| c.is_ascii_digit()) {
                        if let Ok(number) = text.trim().parse::<i64>() {
                            value = json!(number);
                        }
                    }
                }
            }
            if kind == "boolean" {
                if let Some(text) = value
                    .as_str()
                    .map(str::to_lowercase)
                    .filter(|t| t == "true" || t == "false")
                {
                    value = json!(text == "true");
                }
            }
            let fits = match kind {
                "integer" => value.is_i64() || value.is_u64(),
                "boolean" => value.is_boolean(),
                _ => value.is_string(),
            };
            if !fits {
                return Err(fill(&tr("{key} must be a {kind}."), &[("key", key), ("kind", kind)]));
            }
            if let Some(choices) = spec.get("enum").and_then(Value::as_array) {
                if !choices.contains(&value) {
                    let listed: Vec<&str> = choices.iter().filter_map(Value::as_str).collect();
                    return Err(fill(
                        &tr("{key} must be one of {choices}."),
                        &[("key", key), ("choices", &listed.join(", "))],
                    ));
                }
            }
            let (minimum, maximum) = (
                spec.get("minimum").and_then(Value::as_i64),
                spec.get("maximum").and_then(Value::as_i64),
            );
            if let Some(number) = value.as_i64() {
                if minimum.is_some_and(|m| number < m) || maximum.is_some_and(|m| number > m) {
                    let show = |v: Option<i64>| v.map_or("None".to_string(), |v| v.to_string());
                    return Err(fill(
                        &tr("{key} must be from {minimum} to {maximum}."),
                        &[("key", key), ("minimum", &show(minimum)), ("maximum", &show(maximum))],
                    ));
                }
            }
            if value.as_str().is_some_and(|text| text.trim().is_empty()) {
                return Err(fill(&tr("{key} is empty."), &[("key", key)]));
            }
            clean.insert(key.clone(), value);
        }
        Ok(clean)
    }
}

fn none() -> Value {
    json!({})
}
fn percent() -> Value {
    json!({"percent": {"type": "integer", "minimum": 0, "maximum": 100}})
}
fn enabled() -> Value {
    json!({"enabled": {"type": "boolean"}})
}
fn query() -> Value {
    json!({"query": {"type": "string"}})
}
fn name() -> Value {
    json!({"name": {"type": "string"}})
}
fn url() -> Value {
    json!({"url": {"type": "string"}})
}

macro_rules! action {
    ($module:ident :: $name:ident, $description:expr, $risk:expr, $group:expr, $params:expr) => {
        action!($module::$name, $description, $risk, $group, $params, false, false)
    };
    ($module:ident :: $name:ident, $description:expr, $risk:expr, $group:expr, $params:expr, $untrusted:expr, $outward:expr) => {
        Action {
            name: stringify!($name),
            description: $description,
            risk: $risk,
            group: $group,
            untrusted: $untrusted,
            outward: $outward,
            params: $params,
            prepare: $module::$name,
        }
    };
}

/// The actions, in the order the model is told them.
pub static ACTIONS: [Action; 24] = [
    action!(
        reading::get_status,
        "Tell the date and time, battery, network, Wi-Fi, Bluetooth, volume, brightness, keyboard layout, and free disk space.",
        "read",
        None,
        none
    ),
    action!(apps::list_apps, "List the installed apps.", "read", None, none),
    action!(
        reading::search_files,
        "Search the person's files by name.",
        "read",
        None,
        query,
        true,
        false
    ),
    action!(
        reading::use_skill,
        "Read the instructions of a skill, before a request it is for.",
        "read",
        None,
        name
    ),
    action!(
        screen::get_windows,
        "Tell which windows are open on each workspace, with their titles, which workspace is on the screen, and which apps run in the background.",
        "see",
        Some("screen"),
        none,
        true,
        false
    ),
    action!(
        screen::look_at_screen,
        "Look at what a workspace shows, as pictures: 0 for the one on the screen now.",
        "see",
        Some("screen"),
        || json!({"workspace": {"type": "integer", "minimum": 0, "maximum": 20}}),
        true,
        false
    ),
    action!(
        reading::read_web_page,
        "Read what the web page at an address says, such as shapebit.software or example.org/news.",
        "see",
        Some("web"),
        url,
        true,
        true
    ),
    action!(
        reading::search_wikipedia,
        "Search Wikipedia, only when the person asks to look something up, or for a fact you don't know.",
        "see",
        Some("web"),
        query,
        true,
        true
    ),
    action!(
        apps::open_url,
        "Open a web page in the person's browser.",
        "change",
        Some("windows"),
        url
    ),
    action!(
        settings::set_brightness,
        "Set the display's brightness.",
        "change",
        Some("settings"),
        percent
    ),
    action!(
        settings::set_volume,
        "Set the sound output volume.",
        "change",
        Some("settings"),
        percent
    ),
    action!(
        settings::set_mute,
        "Mute or unmute a sound device.",
        "change",
        Some("settings"),
        || json!({"device": {"type": "string", "enum": ["speaker", "microphone"]}, "muted": {"type": "boolean"}})
    ),
    action!(
        settings::set_do_not_disturb,
        "Turn Do Not Disturb on or off.",
        "change",
        Some("settings"),
        enabled
    ),
    action!(
        settings::set_keyboard_layout,
        "Switch the keyboard layout.",
        "change",
        Some("settings"),
        || json!({"layout": {"type": "string", "description": "XKB code, such as us or pl"}})
    ),
    action!(
        settings::set_wifi,
        "Turn Wi-Fi on or off.",
        "change",
        Some("connections"),
        enabled
    ),
    action!(
        settings::set_bluetooth,
        "Turn Bluetooth on or off.",
        "change",
        Some("connections"),
        enabled
    ),
    action!(
        apps::open_app,
        "Open an installed application.",
        "change",
        Some("windows"),
        name
    ),
    action!(
        apps::move_window_to_workspace,
        "Move the focused window to a workspace.",
        "change",
        Some("windows"),
        || json!({"workspace": {"type": "integer", "minimum": 1, "maximum": 8}})
    ),
    action!(
        apps::take_screenshot,
        "Take a screenshot.",
        "change",
        Some("windows"),
        || json!({"target": {"type": "string", "enum": ["area", "window", "screen"]}})
    ),
    action!(apps::lock_screen, "Lock the screen.", "change", Some("windows"), none),
    action!(settings::power_off, "Shut the computer down.", "confirm", None, none),
    action!(settings::restart, "Restart the computer.", "confirm", None, none),
    action!(apps::install_app, "Install an app from Flathub.", "confirm", None, name),
    action!(apps::remove_app, "Remove an installed app.", "confirm", None, name),
];

pub fn find(name: &str) -> Option<&'static Action> {
    ACTIONS.iter().find(|a| a.name == name)
}

pub fn tools() -> Value {
    Value::Array(ACTIONS.iter().map(Action::schema).collect())
}

fn text(arguments: &Map<String, Value>, key: &str) -> String {
    arguments.get(key).and_then(Value::as_str).unwrap_or("").to_string()
}

fn number(arguments: &Map<String, Value>, key: &str) -> i64 {
    arguments.get(key).and_then(Value::as_i64).unwrap_or(0)
}

fn flag(arguments: &Map<String, Value>, key: &str) -> bool {
    arguments.get(key).and_then(Value::as_bool).unwrap_or(false)
}

fn on_off(on: bool) -> &'static str {
    if on { "on" } else { "off" }
}

#[cfg(test)]
mod tests {
    use std::collections::HashSet;

    use super::*;

    #[test]
    fn arguments_are_checked_and_mended_where_plain() {
        let brightness = find("set_brightness").unwrap();
        assert_eq!(
            Value::Object(brightness.check(&json!({"percent": "40"})).unwrap()),
            json!({"percent": 40})
        );
        assert_eq!(
            Value::Object(brightness.check(&json!({"percent": 40.0})).unwrap()),
            json!({"percent": 40})
        );
        for wrong in [
            json!({}),
            json!({"percent": 101}),
            json!({"percent": true}),
            json!({"percent": "much"}),
            json!([]),
        ] {
            assert!(brightness.check(&wrong).is_err(), "{wrong}");
        }
        assert!(
            brightness
                .check(&json!({"percent": 150}))
                .unwrap_err()
                .contains("from 0 to 100")
        );
        let mute = find("set_mute").unwrap();
        assert_eq!(
            Value::Object(mute.check(&json!({"device": "speaker", "muted": "true"})).unwrap()),
            json!({"device": "speaker", "muted": true})
        );
        let error = mute.check(&json!({"device": "headphones", "muted": true})).unwrap_err();
        assert!(error.contains("one of speaker, microphone"), "{error}");
        assert!(
            find("open_app")
                .unwrap()
                .check(&json!({"name": " "}))
                .unwrap_err()
                .contains("is empty")
        );
    }

    #[test]
    fn every_action_has_a_risk_and_changes_and_looks_have_a_group() {
        let names = |test: fn(&Action) -> bool| -> HashSet<&str> {
            ACTIONS.iter().filter(|a| test(a)).map(|a| a.name).collect()
        };
        for action in &ACTIONS {
            assert!(["read", "see", "change", "confirm"].contains(&action.risk));
            assert_eq!(
                action.group.is_some_and(|g| GROUPS.contains(&g)),
                ["change", "see"].contains(&action.risk),
                "{}",
                action.name
            );
        }
        assert_eq!(
            names(|a| a.group == Some("screen")),
            HashSet::from(["get_windows", "look_at_screen"])
        );
        // What brings text from elsewhere into the request.
        assert_eq!(
            names(|a| a.group == Some("web")),
            HashSet::from(["read_web_page", "search_wikipedia"])
        );
        assert_eq!(
            names(|a| a.untrusted),
            HashSet::from([
                "search_files",
                "get_windows",
                "look_at_screen",
                "read_web_page",
                "search_wikipedia"
            ])
        );
        // What sends what it is given out.
        assert_eq!(
            names(|a| a.outward),
            HashSet::from(["read_web_page", "search_wikipedia"])
        );
        assert_eq!(
            names(|a| a.risk == "confirm"),
            HashSet::from(["power_off", "restart", "install_app", "remove_app"])
        );
        assert_eq!(groups().len(), GROUPS.len());
    }

    #[test]
    fn a_tool_tells_the_model_what_it_takes() {
        let schema = find("set_mute").unwrap().schema();
        assert_eq!(schema["function"]["parameters"]["required"], json!(["device", "muted"]));
        assert_eq!(
            find("lock_screen").unwrap().schema()["function"]["parameters"]["required"],
            json!([])
        );
    }
}
