// Screenshots and picking a color: the capture overlay, when the person picks
// what to take, or else grim and slurp.

use glib::Variant;
use glib::prelude::*;
use serde_json::{Value, json};

use crate::request::{self, Answer, CANCELLED, CHOSEN, ENDED, Request, Results};

/// The capture overlay's answer: the screenshot's file.
fn screenshot_results(answer: &Value) -> Answer {
    let path = request::field(answer, "path");
    if path.is_empty() {
        return (
            if answer.get("path").is_some() { CANCELLED } else { ENDED },
            Results::new(),
        );
    }
    (
        CHOSEN,
        Results::from([("uri".to_string(), request::uri(path).to_variant())]),
    )
}

/// Where a screenshot nobody picks goes: Pictures/Screenshots.
fn screenshot_path() -> String {
    let pictures =
        glib::user_special_dir(glib::UserDirectory::Pictures).unwrap_or_else(|| glib::home_dir().join("Pictures"));
    let folder = pictures.join("Screenshots");
    let _ = std::fs::create_dir_all(&folder);
    let name = glib::DateTime::now_local()
        .and_then(|now| now.format("Screenshot %F %H-%M-%S.png"))
        .map(|n| n.to_string())
        .unwrap_or_else(|_| "Screenshot.png".to_string());
    folder.join(name).to_string_lossy().into_owned()
}

async fn take_screenshot(request: Request) {
    let path = screenshot_path();
    let (response, results) = match Request::run(&["grim", &path]).await {
        Some(_) => screenshot_results(&json!({"path": path})),
        None => (ENDED, Results::new()),
    };
    request.answer(response, results);
}

/// The color of the pixel the person clicks, with slurp, read from grim.
async fn pick_color(request: Request) {
    let picked = Request::run(&["slurp", "-p"]).await.unwrap_or_default();
    if picked.is_empty() {
        request.answer(CANCELLED, Results::new());
        return;
    }
    let geometry = String::from_utf8_lossy(&picked).trim().to_string();
    // A binary PPM ends with the pixel's red, green, and blue bytes.
    match Request::run(&["grim", "-g", &geometry, "-t", "ppm", "-"]).await {
        Some(out) if out.len() >= 3 => {
            let [r, g, b] = [0, 1, 2].map(|i| f64::from(out[out.len() - 3 + i]) / 255.0);
            request.answer(CHOSEN, Results::from([("color".to_string(), (r, g, b).to_variant())]));
        }
        _ => request.answer(ENDED, Results::new()),
    }
}

pub fn screenshot(
    connection: &gio::DBusConnection,
    method: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    let handle = request::arg(&parameters, 0);
    let options = request::options(&parameters, 3);
    let request = Request::new(connection, invocation, &handle);
    let main = glib::MainContext::default();
    if method != "Screenshot" {
        main.spawn_local(pick_color(request));
    } else if request::flag(&options, "interactive", false) {
        request.ask_shell(json!({"portal": "screenshot"}), screenshot_results);
    } else {
        main.spawn_local(take_screenshot(request));
    }
}
