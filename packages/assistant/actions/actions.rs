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
// (conversation/Assistant.qml) through `qs ipc`.

use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};

use crate::system::{self, RunError, env, fill, home, new_id};
use crate::translations::tr;
use crate::{skills, web};

const HELPERS: &str = "/usr/libexec/desktop";
// The widest picture of the screen the model gets, in pixels, and how many
// windows of a workspace that isn't shown it gets pictures of.
const SHOT_WIDTH: f64 = 1024.0;
const MOST_WINDOWS: usize = 3;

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
    ($name:ident, $description:expr, $risk:expr, $group:expr, $params:expr) => {
        action!($name, $description, $risk, $group, $params, false, false)
    };
    ($name:ident, $description:expr, $risk:expr, $group:expr, $params:expr, $untrusted:expr, $outward:expr) => {
        Action {
            name: stringify!($name),
            description: $description,
            risk: $risk,
            group: $group,
            untrusted: $untrusted,
            outward: $outward,
            params: $params,
            prepare: $name,
        }
    };
}

/// The actions, in the order the model is told them.
pub static ACTIONS: [Action; 24] = [
    action!(
        get_status,
        "Tell the date and time, battery, network, Wi-Fi, Bluetooth, volume, brightness, keyboard layout, and free disk space.",
        "read",
        None,
        none
    ),
    action!(list_apps, "List the installed apps.", "read", None, none),
    action!(
        search_files,
        "Search the person's files by name.",
        "read",
        None,
        query,
        true,
        false
    ),
    action!(
        use_skill,
        "Read the instructions of a skill, before a request it is for.",
        "read",
        None,
        name
    ),
    action!(
        get_windows,
        "Tell which windows are open on each workspace, with their titles, which workspace is on the screen, and which apps run in the background.",
        "see",
        Some("screen"),
        none,
        true,
        false
    ),
    action!(
        look_at_screen,
        "Look at what a workspace shows, as pictures: 0 for the one on the screen now.",
        "see",
        Some("screen"),
        || json!({"workspace": {"type": "integer", "minimum": 0, "maximum": 20}}),
        true,
        false
    ),
    action!(
        read_web_page,
        "Read what the web page at an address says, such as shapebit.software or example.org/news.",
        "see",
        Some("web"),
        url,
        true,
        true
    ),
    action!(
        search_wikipedia,
        "Search Wikipedia, only when the person asks to look something up, or for a fact you don't know.",
        "see",
        Some("web"),
        query,
        true,
        true
    ),
    action!(
        open_url,
        "Open a web page in the person's browser.",
        "change",
        Some("windows"),
        url
    ),
    action!(
        set_brightness,
        "Set the display's brightness.",
        "change",
        Some("settings"),
        percent
    ),
    action!(
        set_volume,
        "Set the sound output volume.",
        "change",
        Some("settings"),
        percent
    ),
    action!(
        set_mute,
        "Mute or unmute a sound device.",
        "change",
        Some("settings"),
        || json!({"device": {"type": "string", "enum": ["speaker", "microphone"]}, "muted": {"type": "boolean"}})
    ),
    action!(
        set_do_not_disturb,
        "Turn Do Not Disturb on or off.",
        "change",
        Some("settings"),
        enabled
    ),
    action!(
        set_keyboard_layout,
        "Switch the keyboard layout.",
        "change",
        Some("settings"),
        || json!({"layout": {"type": "string", "description": "XKB code, such as us or pl"}})
    ),
    action!(
        set_wifi,
        "Turn Wi-Fi on or off.",
        "change",
        Some("connections"),
        enabled
    ),
    action!(
        set_bluetooth,
        "Turn Bluetooth on or off.",
        "change",
        Some("connections"),
        enabled
    ),
    action!(
        open_app,
        "Open an installed application.",
        "change",
        Some("windows"),
        name
    ),
    action!(
        move_window_to_workspace,
        "Move the focused window to a workspace.",
        "change",
        Some("windows"),
        || json!({"workspace": {"type": "integer", "minimum": 1, "maximum": 8}})
    ),
    action!(
        take_screenshot,
        "Take a screenshot.",
        "change",
        Some("windows"),
        || json!({"target": {"type": "string", "enum": ["area", "window", "screen"]}})
    ),
    action!(lock_screen, "Lock the screen.", "change", Some("windows"), none),
    action!(power_off, "Shut the computer down.", "confirm", None, none),
    action!(restart, "Restart the computer.", "confirm", None, none),
    action!(install_app, "Install an app from Flathub.", "confirm", None, name),
    action!(remove_app, "Remove an installed app.", "confirm", None, name),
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

// Reading.

fn battery() -> String {
    let sysfs = PathBuf::from(env("ASSISTANT_SYSFS").unwrap_or_else(|| "/sys".into()));
    let mut supplies: Vec<PathBuf> = std::fs::read_dir(sysfs.join("class/power_supply"))
        .map(|entries| entries.flatten().map(|e| e.path()).collect())
        .unwrap_or_default();
    supplies.sort();
    let read = |path: PathBuf| std::fs::read_to_string(path).map(|t| t.trim().to_string());
    for supply in supplies {
        if read(supply.join("type")).is_ok_and(|t| t == "Battery") {
            if let (Ok(capacity), Ok(status)) = (read(supply.join("capacity")), read(supply.join("status"))) {
                return format!("{capacity}%, {}", status.to_lowercase());
            }
        }
    }
    "none".into()
}

/// The speakers' level, 0 to 100, and whether they are muted.
fn volume() -> Result<(i64, bool), Failed> {
    let said = run(&["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"], 20)?;
    let words: Vec<&str> = said.split_whitespace().collect();
    let level: f64 = words.get(1).and_then(|w| w.parse().ok()).ok_or("unknown")?;
    Ok(((level * 100.0).round() as i64, words.contains(&"[MUTED]")))
}

fn brightness() -> Result<i64, Failed> {
    // device,class,current,percent,max
    let said = run(&["brightnessctl", "--class=backlight", "--machine-readable"], 20)?;
    said.split(',')
        .nth(3)
        .and_then(|p| p.trim_end_matches('%').parse().ok())
        .ok_or_else(|| "unknown".into())
}

fn wifi_on() -> Result<bool, Failed> {
    Ok(run(&["nmcli", "radio", "wifi"], 20)?.trim() == "enabled")
}

fn bluetooth_on() -> Result<bool, Failed> {
    Ok(run(&["bluetoothctl", "show"], 20)?
        .lines()
        .any(|line| line.trim() == "Powered: yes"))
}

fn free_space(path: &Path) -> Result<f64, Failed> {
    let path = std::ffi::CString::new(path.as_os_str().as_encoded_bytes()).map_err(|e| e.to_string())?;
    let mut stat: libc::statvfs = unsafe { std::mem::zeroed() };
    // SAFETY: a path that ends with NUL, and a statvfs to fill.
    if unsafe { libc::statvfs(path.as_ptr(), &mut stat) } != 0 {
        return Err(std::io::Error::last_os_error().to_string());
    }
    Ok(stat.f_bavail as f64 * stat.f_frsize as f64)
}

fn get_status(context: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    let context = context.clone();
    Ok(Plan::new(tr("Check the computer's status"), move || {
        let time = run(&["env", "LC_ALL=C", "date", "+%A %d %B %Y, %H:%M %Z"], 20).unwrap_or_default();
        let mut facts = vec![("time", Ok(time.trim().to_string()))];
        facts.push(("battery", Ok(battery())));
        facts.push((
            "network",
            (|| {
                let said = run(&["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"], 20)?;
                let connected: Vec<String> = said
                    .lines()
                    .filter_map(|line| {
                        let mut parts = line.splitn(3, ':');
                        let (kind, state, name) = (parts.next()?, parts.next()?, parts.next()?);
                        (state == "connected").then(|| format!("{kind} {name}"))
                    })
                    .collect();
                Ok(if connected.is_empty() {
                    "not connected".into()
                } else {
                    connected.join(", ")
                })
            })(),
        ));
        facts.push(("wifi", wifi_on().map(|on| on_off(on).into())));
        facts.push(("bluetooth", bluetooth_on().map(|on| on_off(on).into())));
        facts.push((
            "volume",
            volume().map(|(level, muted)| format!("{level}%{}", if muted { ", muted" } else { "" })),
        ));
        facts.push(("brightness", brightness().map(|b| format!("{b}%"))));
        facts.push(("keyboard layout", context.shell("keyboardLayout", &[])));
        facts.push((
            "free disk space",
            free_space(&home()).map(|free| format!("{:.1} GB", free / 1e9)),
        ));
        let said: Vec<String> = facts
            .into_iter()
            .map(|(name, fact): (&str, Result<String, Failed>)| {
                format!("{name}: {}", fact.unwrap_or_else(|_| "unknown".into()))
            })
            .collect();
        Ok(Done::said(said.join("; ")))
    }))
}

fn application_dirs() -> Vec<PathBuf> {
    let data = system::xdg("XDG_DATA_HOME", ".local/share");
    let mut dirs = vec![data.clone(), data.join("flatpak/exports/share")];
    let shared = env("XDG_DATA_DIRS").unwrap_or_else(|| "/usr/local/share:/usr/share".into());
    dirs.extend(shared.split(':').filter(|d| !d.is_empty()).map(PathBuf::from));
    dirs.push(PathBuf::from("/var/lib/flatpak/exports/share"));
    let mut seen = HashSet::new();
    dirs.into_iter()
        .filter(|d| seen.insert(d.clone()))
        .map(|d| d.join("applications"))
        .collect()
}

/// An app a person can open, from its desktop entry.
#[derive(Clone)]
struct App {
    id: String,
    name: String,
    words: Vec<String>,
    class: String,
}

fn desktop_files(directory: &Path, found: &mut Vec<PathBuf>) {
    let Ok(entries) = std::fs::read_dir(directory) else {
        return;
    };
    for entry in entries.flatten() {
        let path = entry.path();
        if path.is_dir() {
            desktop_files(&path, found);
        } else if path.extension().is_some_and(|e| e == "desktop") {
            found.push(path);
        }
    }
}

/// The apps a person can open; the first entry of an id wins.
fn desktop_entries() -> Vec<App> {
    let mut seen = HashSet::new();
    let mut found = Vec::new();
    for directory in application_dirs() {
        let mut paths = Vec::new();
        desktop_files(&directory, &mut paths);
        paths.sort();
        for path in paths {
            let id = path
                .strip_prefix(&directory)
                .unwrap_or(&path)
                .to_string_lossy()
                .replace('/', "-");
            if seen.contains(&id) {
                continue;
            }
            let Ok(bytes) = std::fs::read(&path) else { continue };
            seen.insert(id.clone());
            let mut fields: Vec<(String, String)> = Vec::new();
            let mut section = String::new();
            for line in String::from_utf8_lossy(&bytes).lines() {
                let line = line.trim();
                if line.starts_with('[') {
                    section = line.to_string();
                } else if section == "[Desktop Entry]" {
                    if let Some((key, value)) = line.split_once('=') {
                        if !fields.iter().any(|(k, _)| k == key.trim()) {
                            fields.push((key.trim().to_string(), value.trim().to_string()));
                        }
                    }
                }
            }
            let field = |name: &str| fields.iter().find(|(k, _)| k == name).map(|(_, v)| v.as_str());
            let hidden = field("NoDisplay") == Some("true") || field("Hidden") == Some("true");
            let (Some(name), false, Some("Application")) = (field("Name"), hidden, field("Type")) else {
                continue;
            };
            let mut words = vec![field("GenericName").unwrap_or("")];
            words.extend(field("Keywords").unwrap_or("").split(';'));
            found.push(App {
                id,
                name: name.to_string(),
                words: words
                    .into_iter()
                    .filter(|w| !w.is_empty())
                    .map(str::to_lowercase)
                    .collect(),
                class: field("StartupWMClass").unwrap_or("").to_string(),
            });
        }
    }
    found
}

fn app_names(apps: &[App]) -> Vec<String> {
    let mut names: Vec<String> = apps.iter().map(|a| a.name.clone()).collect();
    names.sort();
    names.dedup();
    names
}

/// The desktop id and name of the app called `name`, or Failed with the choices.
fn find_app(name: &str) -> Result<(String, String), Failed> {
    let wanted = name.trim().to_lowercase();
    let entries = desktop_entries();
    let mut ranked: Vec<(u8, String, String)> = entries
        .iter()
        .filter_map(|app| {
            let own = app.name.to_lowercase();
            let score = if own == wanted {
                4
            } else if own.starts_with(&wanted) || wanted.starts_with(&own) {
                3
            } else if own.contains(&wanted) {
                2
            } else if app.words.iter().any(|w| w.contains(&wanted)) {
                1
            } else {
                0
            };
            (score > 0).then(|| (score, app.name.clone(), app.id.clone()))
        })
        .collect();
    ranked.sort_by(|a, b| b.cmp(a));
    let Some(top) = ranked.first().map(|r| r.0) else {
        let names: Vec<String> = app_names(&entries).into_iter().take(40).collect();
        return Err(fill(
            &tr("No app called {name} is installed. Installed apps: {names}."),
            &[("name", name), ("names", &names.join(", "))],
        ));
    };
    let best: Vec<&(u8, String, String)> = ranked.iter().filter(|r| r.0 == top).collect();
    if best.len() > 1 && top < 4 {
        let apps: Vec<&str> = best.iter().take(8).map(|r| r.1.as_str()).collect();
        return Err(fill(
            &tr("More than one app matches {name}: {apps}. Ask which one."),
            &[("name", name), ("apps", &apps.join(", "))],
        ));
    }
    Ok((best[0].2.clone(), best[0].1.clone()))
}

fn list_apps(_: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    Ok(Plan::new(tr("List the installed apps"), || {
        Ok(Done::said(app_names(&desktop_entries()).join(", ")))
    }))
}

/// Files under `folder`, not hidden, whose names hold `wanted`, depth first,
/// until there are enough or the time is up.
fn search(folder: &Path, home: &Path, wanted: &str, found: &mut Vec<String>, deadline: Instant) {
    let Ok(entries) = std::fs::read_dir(folder) else { return };
    let mut folders = Vec::new();
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if entry.file_type().is_ok_and(|t| t.is_dir()) {
            if !name.starts_with('.') {
                folders.push(entry.path());
            }
        } else if name.to_lowercase().contains(wanted) {
            found.push(
                entry
                    .path()
                    .strip_prefix(home)
                    .unwrap_or(&entry.path())
                    .to_string_lossy()
                    .into_owned(),
            );
        }
    }
    for folder in folders {
        if found.len() >= 20 || Instant::now() > deadline {
            return;
        }
        search(&folder, home, wanted, found, deadline);
    }
}

fn search_files(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let query = text(arguments, "query");
    let title = fill(&tr("Search files for “{query}”"), &[("query", &query)]);
    Ok(Plan::new(title, move || {
        let home = home();
        let mut found = Vec::new();
        search(
            &home,
            &home,
            &query.to_lowercase(),
            &mut found,
            Instant::now() + Duration::from_secs(5),
        );
        found.truncate(20);
        Ok(Done::said(if found.is_empty() {
            format!("No file named like {query}.")
        } else {
            format!("Found in the home folder: {}", found.join("; "))
        }))
    }))
}

fn use_skill(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let name = text(arguments, "name");
    let found = skills::load();
    let Some(skill) = found.iter().find(|s| s.name == name.trim().to_lowercase()).cloned() else {
        let names: Vec<&str> = found.iter().map(|s| s.name.as_str()).collect();
        let listed = if names.is_empty() { tr("none") } else { names.join(", ") };
        return Err(fill(
            &tr("No skill is called {name}. Skills: {skills}."),
            &[("name", &name), ("skills", &listed)],
        ));
    };
    let title = fill(&tr("Use the {name} skill"), &[("name", &skill.name)]);
    let mut plan = Plan::new(title, move || Ok(Done::said(skill.instructions)));
    if let Some(temperature) = found
        .iter()
        .find(|s| s.name == name.trim().to_lowercase())
        .and_then(|s| s.temperature)
    {
        plan.options.insert("temperature".into(), json!(temperature));
    }
    Ok(plan)
}

// Seeing the screen: what the compositor tells, and pictures for a model that
// reads them. Pictures go only to the request that took them (daemon/work.rs).

fn hyprctl(what: &str) -> Result<Value, Failed> {
    serde_json::from_str(&run(&["hyprctl", what, "-j"], 20)?).map_err(|_| tr("The compositor gave no answer."))
}

/// A function from a window's class to its app's name, by the desktop entries.
fn window_names() -> impl Fn(&str) -> String {
    let mut names: Vec<(String, String)> = Vec::new();
    let apps = desktop_entries();
    for app in &apps {
        let id = app.id.strip_suffix(".desktop").unwrap_or(&app.id).to_lowercase();
        names.retain(|(k, _)| *k != id);
        names.push((id, app.name.clone()));
        let class = app.class.to_lowercase();
        if !class.is_empty() && !names.iter().any(|(k, _)| *k == class) {
            names.push((class, app.name.clone()));
        }
    }
    move |class: &str| {
        let wanted = class.to_lowercase();
        names
            .iter()
            .find(|(k, _)| *k == wanted)
            .map(|(_, v)| v.clone())
            .unwrap_or_else(|| {
                if class.is_empty() {
                    "A window".into()
                } else {
                    class.to_string()
                }
            })
    }
}

struct Window {
    workspace: i64,
    app: String,
    title: String,
    id: String,
    width: f64,
    focused: bool,
}

fn workspace_of(value: &Value) -> i64 {
    value
        .pointer("/activeWorkspace/id")
        .and_then(Value::as_i64)
        .unwrap_or(0)
}

/// The open windows, on workspaces (not the special ones), the most
/// recently focused first.
fn windows() -> Result<Vec<Window>, Failed> {
    let name = window_names();
    let focused = hyprctl("activewindow")?.get("address").cloned();
    let mut clients = hyprctl("clients")?.as_array().cloned().unwrap_or_default();
    clients.sort_by_key(|c| c.get("focusHistoryID").and_then(Value::as_i64).unwrap_or(0));
    Ok(clients
        .iter()
        .filter(|c| c.get("mapped").and_then(Value::as_bool).unwrap_or(true))
        .filter(|c| c.pointer("/workspace/id").and_then(Value::as_i64).unwrap_or(0) > 0)
        .map(|c| Window {
            workspace: c.pointer("/workspace/id").and_then(Value::as_i64).unwrap_or(0),
            app: name(c.get("class").and_then(Value::as_str).unwrap_or("")),
            title: system::first(c.get("title").and_then(Value::as_str).unwrap_or("").trim(), 120),
            id: match c.get("stableId") {
                Some(Value::String(id)) => id.clone(),
                Some(Value::Number(id)) => id.to_string(),
                _ => String::new(),
            },
            width: c.pointer("/size/0").and_then(Value::as_f64).unwrap_or(SHOT_WIDTH),
            focused: focused.is_some() && c.get("address") == focused.as_ref(),
        })
        .collect())
}

fn label(window: &Window) -> String {
    let said = if window.title.is_empty() || window.title == window.app {
        window.app.clone()
    } else {
        format!("{} “{}”", window.app, window.title)
    };
    if window.focused {
        format!("{said} (focused)")
    } else {
        said
    }
}

fn count(number: usize, word: &str) -> String {
    format!("{number} {word}{}", if number == 1 { "" } else { "s" })
}

/// The apps running without a window that tell of it: with an icon on the
/// bar, or a Flatpak that runs.
fn background_apps(context: &Context, open: &[Window]) -> Vec<String> {
    let mut found: Vec<String> = context
        .shell("backgroundApps", &[])
        .map(|said| {
            said.lines()
                .map(str::trim)
                .filter(|l| !l.is_empty())
                .map(str::to_string)
                .collect()
        })
        .unwrap_or_default();
    let running = run(&["flatpak", "ps", "--columns=application"], 20).unwrap_or_default();
    let name = window_names();
    let shown: HashSet<&str> = open.iter().map(|w| w.app.as_str()).collect();
    found.extend(
        running
            .split_whitespace()
            .map(&name)
            .filter(|app| !shown.contains(app.as_str())),
    );
    let mut seen = HashSet::new();
    found.into_iter().filter(|app| seen.insert(app.clone())).collect()
}

fn get_windows(context: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    let context = context.clone();
    Ok(Plan::new(tr("Check the open windows"), move || {
        let monitors = hyprctl("monitors")?.as_array().cloned().unwrap_or_default();
        let focused = |m: &&Value| m.get("focused").and_then(Value::as_bool).unwrap_or(false);
        let here = monitors.iter().find(focused).map(workspace_of);
        let elsewhere: HashSet<i64> = monitors.iter().filter(|m| !focused(m)).map(workspace_of).collect();
        let found = windows()?;
        let mut numbers: Vec<i64> = found.iter().map(|w| w.workspace).chain(here).collect();
        numbers.sort();
        numbers.dedup();
        let used: HashSet<i64> = found.iter().map(|w| w.workspace).collect();
        let mut lines = vec![format!(
            "{} open, on {}.",
            count(found.len(), "window"),
            count(used.len(), "workspace")
        )];
        for number in numbers {
            let on: Vec<&Window> = found.iter().filter(|w| w.workspace == number).collect();
            let place = if Some(number) == here {
                ", on the screen now"
            } else if elsewhere.contains(&number) {
                ", on another screen"
            } else {
                ""
            };
            let listed: Vec<String> = on.iter().map(|w| label(w)).collect();
            let listed = if on.is_empty() {
                String::new()
            } else {
                format!(": {}", listed.join("; "))
            };
            lines.push(format!(
                "Workspace {number}{place}: {}{listed}.",
                count(on.len(), "window")
            ));
        }
        let background = background_apps(&context, &found);
        let background = if background.is_empty() {
            "nothing that shows it".into()
        } else {
            background.join(", ")
        };
        lines.push(format!("Running in the background: {background}."));
        Ok(Done::said(lines.join("\n")))
    }))
}

fn scale_for(width: f64) -> String {
    format!("{:.3}", (SHOT_WIDTH / width.max(1.0)).min(1.0))
}

fn look_at_screen(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    if !context.sees {
        return Err(tr(
            "Seeing the screen needs the Screen understanding download, in Settings > Assistant.",
        ));
    }
    let monitors = hyprctl("monitors")?.as_array().cloned().unwrap_or_default();
    let Some(focused) = monitors
        .iter()
        .position(|m| m.get("focused").and_then(Value::as_bool).unwrap_or(false))
    else {
        return Err(tr("No screen is on."));
    };
    let workspace = number(arguments, "workspace");
    let number = if workspace != 0 {
        workspace
    } else {
        workspace_of(&monitors[focused])
    };
    let shown = monitors.iter().position(|m| workspace_of(m) == number);
    let title = if shown == Some(focused) {
        tr("Look at the screen")
    } else {
        fill(&tr("Look at workspace {number}"), &[("number", &number.to_string())])
    };
    let shots = context.shots.clone();
    let shown = shown.map(|i| monitors[i].clone());
    let plan = Plan::new(title, move || {
        let mut images = Vec::new();
        let mut shot = |args: &[&str]| -> Result<(), Failed> {
            std::fs::create_dir_all(&shots).map_err(|e| e.to_string())?;
            let path = shots.join(format!("{}.jpg", new_id())).to_string_lossy().into_owned();
            let mut command = vec!["grim"];
            command.extend_from_slice(args);
            command.extend_from_slice(&["-t", "jpeg", "-q", "80", &path]);
            run(&command, 20)?;
            images.push(path);
            Ok(())
        };
        let on: Vec<Window> = windows()?.into_iter().filter(|w| w.workspace == number).collect();
        let listed: Vec<String> = on.iter().map(label).collect();
        let listed = if listed.is_empty() {
            "no windows".into()
        } else {
            listed.join("; ")
        };
        let output = if let Some(monitor) = shown {
            let scale = monitor
                .get("scale")
                .and_then(Value::as_f64)
                .filter(|s| *s != 0.0)
                .unwrap_or(1.0);
            let width = monitor.get("width").and_then(Value::as_f64).unwrap_or(SHOT_WIDTH);
            shot(&[
                "-o",
                monitor.get("name").and_then(Value::as_str).unwrap_or(""),
                "-s",
                &scale_for(width / scale),
            ])?;
            format!(
                "A picture of workspace {number}, as the screen shows it, follows the tool results. On it: {listed}."
            )
        } else if on.is_empty() {
            format!("Workspace {number} has no windows.")
        } else {
            let pictured = &on[..on.len().min(MOST_WINDOWS)];
            for window in pictured {
                if window.id.is_empty() {
                    return Err(tr("The compositor can't capture single windows."));
                }
                shot(&["-T", &window.id, "-s", &scale_for(window.width)])?;
            }
            let rest = if on.len() > pictured.len() {
                format!(" {} aren't pictured.", count(on.len() - pictured.len(), "more window"))
            } else {
                String::new()
            };
            let order: Vec<String> = pictured
                .iter()
                .enumerate()
                .map(|(i, w)| format!("{}. {}", i + 1, label(w)))
                .collect();
            format!(
                "Workspace {number} isn't on the screen. Pictures of its windows, one each, follow the tool results, in this order: {}.{rest}",
                order.join("; ")
            )
        };
        Ok(Done {
            output,
            undo: None,
            images,
        })
    });
    Ok(plan.detail(tr(
        "The pictures go to the model for this request only, and aren't kept.",
    )))
}

// The web: what pages say, as text (web.rs).

fn site(address: &str) -> String {
    crate::http::Url::parse(address).map_or_else(|| address.to_string(), |url| url.host)
}

/// The address, with https:// if none was given. Nothing is looked up
/// before the person allows it: even the name's lookup tells the site.
fn web_address(url: &str) -> Result<String, Failed> {
    let address = if url.contains("://") {
        url.trim().to_string()
    } else {
        format!("https://{}", url.trim())
    };
    match crate::http::Url::parse(&address) {
        Some(_) => Ok(address),
        None => Err(tr("Only web addresses, http or https, can be used.")),
    }
}

fn read_web_page(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let address = web_address(&text(arguments, "url"))?;
    let title = fill(&tr("Read {site}"), &[("site", &site(&address))]);
    let reading = address.clone();
    Ok(Plan::new(title, move || web::read_page(&reading).map(Done::said)).detail(address))
}

fn search_wikipedia(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let query = text(arguments, "query");
    let title = fill(&tr("Search Wikipedia for “{query}”"), &[("query", &query)]);
    Ok(Plan::new(title, move || web::search_wikipedia(&query).map(Done::said)))
}

fn open_url(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let address = web_address(&text(arguments, "url"))?;
    let context = context.clone();
    let opening = address.clone();
    let title = fill(&tr("Open {site}"), &[("site", &site(&address))]);
    Ok(Plan::new(title, move || {
        context.shell("openUrl", &[&opening])?;
        Ok(Done::said(format!("{} is open in the browser.", site(&opening))))
    })
    .detail(address))
}

// Changing settings, which can be undone.

fn set_brightness(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let percent = number(arguments, "percent");
    let title = fill(
        &tr("Set brightness to {percent}%"),
        &[("percent", &percent.to_string())],
    );
    Ok(Plan::new(title, move || {
        let before = brightness()?;
        run(
            &["brightnessctl", "--class=backlight", "set", &format!("{percent}%")],
            20,
        )?;
        Ok(Done::undone(format!("Brightness is {percent}%."), move || {
            run(
                &["brightnessctl", "--class=backlight", "set", &format!("{before}%")],
                20,
            )
            .map(drop)
        }))
    }))
}

fn set_volume(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let percent = number(arguments, "percent");
    let title = fill(&tr("Set volume to {percent}%"), &[("percent", &percent.to_string())]);
    Ok(Plan::new(title, move || {
        let (before, _) = volume()?;
        run(
            &["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{percent}%")],
            20,
        )?;
        Ok(Done::undone(format!("Volume is {percent}%."), move || {
            run(
                &["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{before}%")],
                20,
            )
            .map(drop)
        }))
    }))
}

fn set_mute(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let muted = flag(arguments, "muted");
    let speaker = text(arguments, "device") == "speaker";
    let node = if speaker {
        "@DEFAULT_AUDIO_SINK@"
    } else {
        "@DEFAULT_AUDIO_SOURCE@"
    };
    let name = if speaker { "the speakers" } else { "the microphone" };
    let title = fill(
        &if muted { tr("Mute {name}") } else { tr("Unmute {name}") },
        &[("name", name)],
    );
    Ok(Plan::new(title, move || {
        let before = run(&["wpctl", "get-volume", node], 20)?.contains("[MUTED]");
        run(&["wpctl", "set-mute", node, if muted { "1" } else { "0" }], 20)?;
        let named = format!("{}{}", name[..1].to_uppercase(), &name[1..]);
        Ok(Done::undone(
            format!("{named} {}.", if muted { "muted" } else { "on" }),
            move || run(&["wpctl", "set-mute", node, if before { "1" } else { "0" }], 20).map(drop),
        ))
    }))
}

fn set_do_not_disturb(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let enabled = flag(arguments, "enabled");
    let context = context.clone();
    let title = if enabled {
        tr("Turn Do Not Disturb on")
    } else {
        tr("Turn Do Not Disturb off")
    };
    Ok(Plan::new(title, move || {
        let before = context.shell("doNotDisturb", &[])? == "true";
        context.shell("setDoNotDisturb", &[if enabled { "true" } else { "false" }])?;
        Ok(Done::undone(
            format!("Do Not Disturb is {}.", on_off(enabled)),
            move || {
                context
                    .shell("setDoNotDisturb", &[if before { "true" } else { "false" }])
                    .map(drop)
            },
        ))
    }))
}

fn set_keyboard_layout(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let code = text(arguments, "layout").trim().to_lowercase();
    let context = context.clone();
    let title = fill(&tr("Switch the keyboard to {code}"), &[("code", &code)]);
    Ok(Plan::new(title, move || {
        let before = context.shell("keyboardLayout", &[])?;
        if context.shell("setKeyboardLayout", &[&code])? != "true" {
            return Err(fill(
                &tr("The {code} layout isn't among the keyboards in Settings > Keyboard."),
                &[("code", &code)],
            ));
        }
        Ok(Done::undone(format!("The keyboard layout is {code}."), move || {
            context.shell("setKeyboardLayout", &[&before]).map(drop)
        }))
    }))
}

fn set_wifi(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let enabled = flag(arguments, "enabled");
    let title = if enabled {
        tr("Turn Wi-Fi on")
    } else {
        tr("Turn Wi-Fi off")
    };
    Ok(Plan::new(title, move || {
        let before = wifi_on()?;
        run(&["nmcli", "radio", "wifi", on_off(enabled)], 20)?;
        Ok(Done::undone(format!("Wi-Fi is {}.", on_off(enabled)), move || {
            run(&["nmcli", "radio", "wifi", on_off(before)], 20).map(drop)
        }))
    }))
}

fn set_bluetooth(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let enabled = flag(arguments, "enabled");
    let title = if enabled {
        tr("Turn Bluetooth on")
    } else {
        tr("Turn Bluetooth off")
    };
    Ok(Plan::new(title, move || {
        let before = bluetooth_on()?;
        run(&["bluetoothctl", "power", on_off(enabled)], 20)?;
        Ok(Done::undone(format!("Bluetooth is {}.", on_off(enabled)), move || {
            run(&["bluetoothctl", "power", on_off(before)], 20).map(drop)
        }))
    }))
}

// Apps and windows.

fn open_app(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let (id, name) = find_app(&text(arguments, "name"))?;
    let context = context.clone();
    let title = fill(&tr("Open {title}"), &[("title", &name)]);
    Ok(Plan::new(title, move || {
        context.shell("launch", &[&id])?;
        Ok(Done::said(format!("Opened {name}.")))
    }))
}

fn move_window_to_workspace(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let workspace = number(arguments, "workspace").to_string();
    let context = context.clone();
    let title = fill(
        &tr("Move the window to workspace {workspace}"),
        &[("workspace", &workspace)],
    );
    Ok(Plan::new(title, move || {
        if context.shell("moveWindow", &[&workspace])? != "true" {
            return Err(tr("No window has the focus."));
        }
        Ok(Done::said(format!("Moved the window to workspace {workspace}.")))
    }))
}

fn take_screenshot(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let target = text(arguments, "target");
    let context = context.clone();
    let title = match target.as_str() {
        "area" => "Capture an area",
        "window" => "Capture the window",
        _ => "Capture the screen",
    };
    Ok(Plan::new(title.into(), move || {
        context.shell("capture", &[&target])?;
        Ok(Done::said("The capture tool is open; the person takes the picture."))
    }))
}

fn lock_screen(context: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    let context = context.clone();
    Ok(Plan::new(tr("Lock the screen"), move || {
        context.shell("lock", &[])?;
        Ok(Done::said("The screen is locked."))
    }))
}

// What asks every time.

fn power_off(_: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    Ok(Plan::new(tr("Shut down"), || {
        run(&["systemctl", "poweroff"], 20).map(|_| Done::said("Shutting down."))
    })
    .detail(tr("Apps that are open close, and unsaved work is lost.")))
}

fn restart(_: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    Ok(Plan::new(tr("Restart"), || {
        run(&["systemctl", "reboot"], 20).map(|_| Done::said("Restarting."))
    })
    .detail(tr("Apps that are open close, and unsaved work is lost.")))
}

fn catalog(args: &[&str]) -> Result<Vec<Value>, Failed> {
    let program = format!("{HELPERS}/app-catalog");
    let mut command = vec![program.as_str()];
    command.extend_from_slice(args);
    for line in run(&command, 120)?.lines() {
        let answer: Value = serde_json::from_str(line).map_err(|error| error.to_string())?;
        if let Some(error) = answer.get("error") {
            return Err(error.as_str().map_or_else(|| error.to_string(), str::to_string));
        }
        if let Some(apps) = answer.get("apps") {
            return Ok(apps.as_array().cloned().unwrap_or_default());
        }
    }
    Ok(Vec::new())
}

fn field(app: &Value, name: &str) -> String {
    app.get(name).and_then(Value::as_str).unwrap_or("").to_string()
}

fn queue(action: &str, app: &Value) -> Result<(), Failed> {
    let program = format!("{HELPERS}/downloads");
    run(
        &[&program, "add", "app", action, &field(app, "id"), &field(app, "name")],
        20,
    )
    .map(drop)
}

fn install_app(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let name = text(arguments, "name");
    let search = || catalog(&["search", "--limit", "8", &name]);
    let found = search().or_else(|_| {
        // Flathub's list may not be downloaded yet.
        catalog(&["refresh"])?;
        search()
    })?;
    let Some(app) = found
        .iter()
        .find(|a| field(a, "name").to_lowercase() == name.to_lowercase())
        .or(found.first())
        .cloned()
    else {
        return Err(fill(&tr("Flathub has no app called {name}."), &[("name", &name)]));
    };
    if catalog(&["installed"])?.iter().any(|a| a.get("id") == app.get("id")) {
        return Err(fill(
            &tr("{name} is already installed."),
            &[("name", &field(&app, "name"))],
        ));
    }
    let title = fill(&tr("Install {name}"), &[("name", &field(&app, "name"))]);
    let detail = fill(
        &tr("{summary} · {id}, from Flathub"),
        &[("summary", &field(&app, "summary")), ("id", &field(&app, "id"))],
    );
    let detail = detail.trim_start_matches([' ', '·']).to_string();
    Ok(Plan::new(title, move || {
        queue("install", &app)?;
        Ok(Done::said(format!(
            "{} is being installed; Settings > Downloads shows how far.",
            field(&app, "name")
        )))
    })
    .detail(detail))
}

fn remove_app(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let name = text(arguments, "name");
    let wanted = name.to_lowercase();
    let installed = catalog(&["installed"])?;
    let app = installed
        .iter()
        .find(|a| field(a, "name").to_lowercase() == wanted)
        .or_else(|| {
            installed
                .iter()
                .find(|a| field(a, "name").to_lowercase().contains(&wanted))
        })
        .cloned();
    let Some(app) = app else {
        return Err(fill(&tr("No installed app is called {name}."), &[("name", &name)]));
    };
    if !app.get("removable").and_then(Value::as_bool).unwrap_or(false) {
        return Err(fill(
            &tr("{name} is part of the system, or installed for everyone, and can't be removed here."),
            &[("name", &field(&app, "name"))],
        ));
    }
    let title = fill(&tr("Remove {name}"), &[("name", &field(&app, "name"))]);
    Ok(Plan::new(title, move || {
        queue("remove", &app)?;
        Ok(Done::said(format!("{} is being removed.", field(&app, "name"))))
    })
    .detail(tr("Its data stays, for if it comes back.")))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::system::tests::Environment;

    fn entry(directory: &Path, name: &str, id: &str, extra: &str) {
        let text =
            format!("[Desktop Entry]\nType=Application\nName={name}\n{extra}\n[Desktop Action new]\nName=New Window\n");
        std::fs::write(directory.join(format!("{id}.desktop")), text).unwrap();
    }

    fn apps(environment: &Environment) {
        let directory = environment.folder.join("share/applications");
        std::fs::create_dir_all(&directory).unwrap();
        environment.set("XDG_DATA_HOME", environment.folder.join("share"));
        environment.set("XDG_DATA_DIRS", environment.folder.join("none"));
        entry(&directory, "Firefox", "org.mozilla.firefox", "Keywords=web;browser;");
        entry(&directory, "Files", "org.gnome.Nautilus", "GenericName=File Manager");
        entry(&directory, "Text Editor", "org.gnome.TextEditor", "");
        entry(&directory, "Fonts", "org.gnome.font-viewer", "");
        entry(&directory, "Hidden", "hidden", "NoDisplay=true");
    }

    fn found(id: &str, name: &str) -> Result<(String, String), Failed> {
        Ok((id.into(), name.into()))
    }

    #[test]
    fn an_app_is_found_by_its_name_or_its_words() {
        let environment = Environment::new();
        apps(&environment);
        assert_eq!(find_app("firefox"), found("org.mozilla.firefox.desktop", "Firefox"));
        assert_eq!(find_app("Files"), found("org.gnome.Nautilus.desktop", "Files"));
        assert_eq!(find_app("browser"), found("org.mozilla.firefox.desktop", "Firefox"));
        assert_eq!(find_app("text"), found("org.gnome.TextEditor.desktop", "Text Editor"));
    }

    #[test]
    fn an_unclear_or_unknown_name_tells_the_choices() {
        let environment = Environment::new();
        apps(&environment);
        let unclear = find_app("f").unwrap_err();
        assert!(
            unclear.starts_with("More than one app matches f: ") && unclear.contains("Files"),
            "{unclear}"
        );
        let unknown = find_app("spreadsheet").unwrap_err();
        assert!(
            unknown.contains("Installed apps: Files, Firefox, Fonts, Text Editor"),
            "{unknown}"
        );
    }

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

    #[test]
    fn a_web_address_is_https_unless_it_says() {
        assert_eq!(web_address(" example.org/news ").unwrap(), "https://example.org/news");
        assert!(web_address("ftp://example.org").is_err());
        assert_eq!(site("https://Example.org/news"), "example.org");
        assert_eq!(scale_for(2048.0), "0.500");
        assert_eq!(scale_for(800.0), "1.000");
    }
}
