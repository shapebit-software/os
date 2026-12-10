// Actions on apps and windows: open, install and remove apps, move windows,
// take screenshots, and lock the screen.

use std::collections::HashSet;
use std::path::{Path, PathBuf};

use serde_json::{Map, Value};

use super::reading::{site, web_address};
use super::{Context, Done, Failed, Plan, number, run, text};
use crate::system::{self, env, fill};
use crate::translations::tr;

const HELPERS: &str = "/usr/libexec/shapebit";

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
pub(super) struct App {
    pub(super) id: String,
    pub(super) name: String,
    words: Vec<String>,
    pub(super) class: String,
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
pub(super) fn desktop_entries() -> Vec<App> {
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
pub(super) fn find_app(name: &str) -> Result<(String, String), Failed> {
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

pub(super) fn list_apps(_: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    Ok(Plan::new(tr("List the installed apps"), || {
        Ok(Done::said(app_names(&desktop_entries()).join(", ")))
    }))
}

pub(super) fn open_url(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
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

// Apps and windows.

pub(super) fn open_app(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let (id, name) = find_app(&text(arguments, "name"))?;
    let context = context.clone();
    let title = fill(&tr("Open {title}"), &[("title", &name)]);
    Ok(Plan::new(title, move || {
        context.shell("launch", &[&id])?;
        Ok(Done::said(format!("Opened {name}.")))
    }))
}

pub(super) fn move_window_to_workspace(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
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

pub(super) fn take_screenshot(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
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

pub(super) fn lock_screen(context: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    let context = context.clone();
    Ok(Plan::new(tr("Lock the screen"), move || {
        context.shell("lock", &[])?;
        Ok(Done::said("The screen is locked."))
    }))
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

pub(super) fn install_app(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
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

pub(super) fn remove_app(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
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
}
