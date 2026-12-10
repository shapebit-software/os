// Actions that see the screen.

use std::collections::HashSet;
use std::time::Duration;

use serde_json::{Map, Value};

use super::apps::desktop_entries;
use super::{Context, Done, Failed, Plan, number, run};
use crate::system::{self, fill, new_id};
use crate::translations::tr;

// The widest picture of the screen the model gets, in pixels, and how many
// windows of a workspace that isn't shown it gets pictures of.
const SHOT_WIDTH: f64 = 1024.0;
const MOST_WINDOWS: usize = 3;

// Seeing the screen: what the compositor tells, and pictures for a model that
// reads them. Pictures go only to the request that took them (daemon/work.rs).

fn hyprctl(what: &str) -> Result<Value, Failed> {
    plumbing::hyprland::ask(what, Duration::from_secs(20)).ok_or_else(|| tr("The compositor gave no answer."))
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

pub(super) fn get_windows(context: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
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

pub(super) fn scale_for(width: f64) -> String {
    format!("{:.3}", (SHOT_WIDTH / width.max(1.0)).min(1.0))
}

pub(super) fn look_at_screen(context: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_picture_is_no_wider_than_the_model_gets() {
        assert_eq!(scale_for(2048.0), "0.500");
        assert_eq!(scale_for(800.0), "1.000");
    }
}
