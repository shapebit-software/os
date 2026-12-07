// The questions the shell asks the person for applications (Question.qml):
// which application opens a file or a link, access, the person's details,
// running in the background, adding a launcher, and setting the wallpaper.

use std::collections::HashMap;
use std::path::PathBuf;

use gio::prelude::*;
use glib::Variant;
use serde_json::{Value, json};

use crate::apps::{app_icon, app_name, icon_of};
use crate::request::{self, Answer, CHOSEN, ENDED, Request, Results, asked, field, truthy};
use crate::translations::tr;
use crate::{OBJECT_PATH, PORTAL};

fn result(name: &str, value: impl ToVariant) -> (String, Variant) {
    (name.to_string(), value.to_variant())
}

/// Which application opens a file or a link, of those that can.
pub fn app_chooser(
    connection: &gio::DBusConnection,
    method: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    if method == "UpdateChoices" {
        // The question keeps the applications it opened with.
        invocation.return_value(None);
        return;
    }
    let handle = request::arg(&parameters, 0);
    let choices = parameters.child_value(3).get::<Vec<String>>().unwrap_or_default();
    let options = request::options(&parameters, 4);
    let filename = request::text(&options, "filename");
    let content_type = request::text(&options, "content_type");
    let token = request::text(&options, "activation_token");
    let question = json!({
        "portal": "question",
        "kind": "open-with",
        "title": if filename.is_empty() { tr("Open with") } else { tr("Open “{filename}” with").replace("{filename}", &filename) },
        "subtitle": if !filename.is_empty() && !content_type.is_empty() { gio::content_type_get_description(&content_type).to_string() } else { String::new() },
        "body": if filename.is_empty() { request::text(&options, "uri") } else { String::new() },
        "apps": choices,
        "app": request::text(&options, "last_choice"),
        "grant": tr("Open"),
        "deny": tr("Cancel"),
    });
    let results = move |answer: &Value| -> Answer {
        let app = field(answer, "app");
        if !truthy(answer.get("granted")) || !choices.iter().any(|c| c == app) {
            return (asked(answer), Results::new());
        }
        let mut found = Results::from([result("choice", app)]);
        if !token.is_empty() {
            found.extend([result("activation_token", &token)]);
        }
        (CHOSEN, found)
    };
    Request::new(connection, invocation, &handle).ask_shell(question, results);
}

/// Whether an application may do something, such as use the camera; with
/// choices the application offers, a box to tick or one option of several
/// each.
pub fn access(connection: &gio::DBusConnection, _: &str, parameters: Variant, invocation: gio::DBusMethodInvocation) {
    let handle = request::arg(&parameters, 0);
    let app_id = request::arg(&parameters, 1);
    let options = request::options(&parameters, 6);
    type Choice = (String, String, Vec<(String, String)>, String);
    let choices: Vec<Choice> = options.lookup("choices").ok().flatten().unwrap_or_default();
    let or = |text: String, otherwise: String| if text.is_empty() { otherwise } else { text };
    let question = json!({
        "portal": "question",
        "kind": "access",
        "icon": or(request::text(&options, "icon"), app_icon(&app_id)),
        "title": request::arg(&parameters, 3),
        "subtitle": request::arg(&parameters, 4),
        "body": request::arg(&parameters, 5),
        "grant": or(request::text(&options, "grant_label"), tr("Allow")),
        "deny": or(request::text(&options, "deny_label"), tr("Deny")),
        "choices": choices.iter().map(|(id, label, offered, value)| json!({
            "id": id, "label": label, "value": value,
            "options": offered.iter().map(|(o, l)| json!({"id": o, "label": l})).collect::<Vec<_>>(),
        })).collect::<Vec<_>>(),
    });
    let results = move |answer: &Value| -> Answer {
        if !truthy(answer.get("granted")) {
            return (asked(answer), Results::new());
        }
        let chosen = answer.get("choices");
        let picked: Vec<(String, String)> = choices
            .iter()
            .map(|(id, _, _, value)| {
                let made = match chosen.and_then(|c| c.get(id)) {
                    Some(Value::String(s)) => s.clone(),
                    Some(other) => other.to_string(),
                    None => value.clone(),
                };
                (id.clone(), made)
            })
            .collect();
        (CHOSEN, Results::from([result("choices", picked)]))
    };
    Request::new(connection, invocation, &handle).ask_shell(question, results);
}

/// The person's name and picture, if they share them.
pub fn account(connection: &gio::DBusConnection, _: &str, parameters: Variant, invocation: gio::DBusMethodInvocation) {
    let handle = request::arg(&parameters, 0);
    let app_id = request::arg(&parameters, 1);
    let options = request::options(&parameters, 3);
    let question = json!({
        "portal": "question",
        "kind": "account",
        "icon": app_icon(&app_id),
        "title": tr("Share your details?"),
        "subtitle": tr("{app} asks for your name and picture.").replace("{app}", &app_name(&app_id)),
        "body": request::text(&options, "reason"),
        "grant": tr("Share"),
        "deny": tr("Cancel"),
    });
    let results = |answer: &Value| -> Answer {
        if !truthy(answer.get("granted")) {
            return (asked(answer), Results::new());
        }
        let image = field(answer, "image");
        let image = if image.is_empty() {
            String::new()
        } else {
            request::uri(image)
        };
        (
            CHOSEN,
            Results::from([
                result("id", field(answer, "id")),
                result("name", field(answer, "name")),
                result("image", image),
            ]),
        )
    };
    Request::new(connection, invocation, &handle).ask_shell(question, results);
}

/// What `hyprctl -j` says, or Null.
fn hyprctl(what: &str) -> Value {
    std::process::Command::new("hyprctl")
        .args(["-j", what])
        .stderr(std::process::Stdio::null())
        .output()
        .ok()
        .and_then(|out| serde_json::from_slice(&out.stdout).ok())
        .unwrap_or(Value::Null)
}

/// The applications with windows, by class: active, 2, if one has focus,
/// otherwise running, 1. Those without are in the background.
fn app_states() -> HashMap<String, Variant> {
    let focused = field(&hyprctl("activewindow"), "class").to_string();
    let clients = hyprctl("clients");
    clients
        .as_array()
        .into_iter()
        .flatten()
        .map(|w| field(w, "class"))
        .filter(|class| !class.is_empty())
        .map(|class| {
            (
                class.to_string(),
                (if class == focused { 2u32 } else { 1u32 }).to_variant(),
            )
        })
        .collect()
}

/// Which applications run in the background, and whether one that does may
/// go on.
pub fn background(
    connection: &gio::DBusConnection,
    method: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    if method == "GetAppState" {
        invocation.return_value(Some(&(app_states(),).to_variant()));
        return;
    }
    let handle = request::arg(&parameters, 0);
    let app_id = request::arg(&parameters, 1);
    let name = request::arg(&parameters, 2);
    let name = if name.is_empty() { app_name(&app_id) } else { name };
    let question = json!({
        "portal": "question",
        "kind": "background",
        "icon": app_icon(&app_id),
        "title": tr("{app} is running in the background").replace("{app}", &name),
        "body": tr("It has no windows open. It can go on running, or quit."),
        "grant": tr("Allow"),
        "deny": tr("Quit"),
    });
    // Allowed, forbidden, or, dismissed, allowed this time.
    let results = |answer: &Value| -> Answer {
        let allowed = if truthy(answer.get("granted")) {
            1u32
        } else if answer.get("granted").is_some() {
            0
        } else {
            2
        };
        (CHOSEN, Results::from([result("result", allowed)]))
    };
    Request::new(connection, invocation, &handle).ask_shell(question, results);
}

/// Tells the portal when windows open, close, or take focus, from Hyprland's
/// events, for applications in the background.
pub fn watch_windows(connection: &gio::DBusConnection) {
    let Ok(signature) = std::env::var("HYPRLAND_INSTANCE_SIGNATURE") else {
        return;
    };
    let path = glib::user_runtime_dir()
        .join("hypr")
        .join(signature)
        .join(".socket2.sock");
    let connection = connection.clone();
    glib::MainContext::default().spawn_local(async move {
        let address = gio::UnixSocketAddress::new(&path);
        let Ok(stream) = gio::SocketClient::new().connect_future(&address).await else {
            return;
        };
        let lines = gio::DataInputStream::new(&stream.input_stream());
        while let Ok(Some(line)) = lines.read_line_utf8_future(glib::Priority::DEFAULT).await {
            let event = line.split(">>").next().unwrap_or("");
            if ["openwindow", "closewindow", "activewindow"].contains(&event) {
                let _ = connection.emit_signal(
                    None,
                    OBJECT_PATH,
                    &format!("{PORTAL}Background"),
                    "RunningApplicationsChanged",
                    None,
                );
            }
        }
    });
}

/// Adding a launcher to Apps, such as for a web application, with the name
/// the person gives it.
pub fn dynamic_launcher(
    connection: &gio::DBusConnection,
    method: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    if method == "RequestInstallToken" {
        // Launchers are added only through the question.
        invocation.return_value(Some(&(2u32,).to_variant()));
        return;
    }
    let handle = request::arg(&parameters, 0);
    let app_id = request::arg(&parameters, 1);
    let name = request::arg(&parameters, 3);
    let icon = parameters
        .child_value(4)
        .as_variant()
        .unwrap_or_else(|| "".to_variant());
    let options = request::options(&parameters, 5);
    let (icon_name, image) = icon_of(&icon, &invocation);
    let web = options.lookup::<u32>("launcher_type").ok().flatten().unwrap_or(1) == 2;
    let question = json!({
        "portal": "question",
        "kind": "launcher",
        "icon": if icon_name.is_empty() { app_icon(&app_id) } else { icon_name },
        "image": image,
        "title": tr("Add to Apps?"),
        "subtitle": tr("{app} adds a launcher to Apps.").replace("{app}", &app_name(&app_id)),
        "body": if web { request::text(&options, "target") } else { String::new() },
        "fields": [{"id": "name", "label": tr("Name"), "value": name, "readOnly": !request::flag(&options, "editable_name", true)}],
        "grant": tr("Add"),
        "deny": tr("Cancel"),
    });
    let results = move |answer: &Value| -> Answer {
        if !truthy(answer.get("granted")) {
            return (asked(answer), Results::new());
        }
        let given = answer.get("fields").map_or("", |f| field(f, "name")).trim();
        let given = if given.is_empty() { name.as_str() } else { given };
        (
            CHOSEN,
            Results::from([result("name", given), ("icon".to_string(), icon)]),
        )
    };
    Request::new(connection, invocation, &handle).ask_shell(question, results);
}

/// Pictures applications set as the wallpaper, kept while they are.
fn wallpapers() -> PathBuf {
    glib::user_data_dir().join("desktop").join("wallpapers")
}

/// A picture an application sets as the wallpaper, kept as the shell's,
/// asking first if the application wants the person to see it.
pub fn wallpaper(
    connection: &gio::DBusConnection,
    _: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    let handle = request::arg(&parameters, 0);
    let app_id = request::arg(&parameters, 1);
    let options = request::options(&parameters, 4);
    let request = Request::response_only(connection, invocation, &handle);
    let source = gio::File::for_uri(&request::arg(&parameters, 3))
        .path()
        .unwrap_or_default();
    let folder = wallpapers();
    let nanoseconds = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos();
    let extension = source
        .extension()
        .map(|e| format!(".{}", e.to_string_lossy()))
        .unwrap_or_default();
    let path = folder.join(format!("{nanoseconds}{extension}"));
    if std::fs::create_dir_all(&folder)
        .and_then(|_| std::fs::copy(&source, &path))
        .is_err()
    {
        request.answer(ENDED, Results::new());
        return;
    }
    let question = json!({
        "portal": "question",
        "kind": "wallpaper",
        "preview": request::flag(&options, "show-preview", false),
        "icon": app_icon(&app_id),
        "image": path.to_string_lossy(),
        "title": tr("Set as wallpaper?"),
        "subtitle": tr("{app} sets the wallpaper.").replace("{app}", &app_name(&app_id)),
        "grant": tr("Set"),
        "deny": tr("Cancel"),
    });
    // Only the picture set is kept.
    let results = move |answer: &Value| -> Answer {
        let granted = truthy(answer.get("granted"));
        for kept in std::fs::read_dir(&folder).into_iter().flatten().flatten() {
            if (kept.file_name() == path.file_name().unwrap_or_default()) != granted {
                let _ = std::fs::remove_file(kept.path());
            }
        }
        (asked(answer), Results::new())
    };
    request.ask_shell(question, results);
}
