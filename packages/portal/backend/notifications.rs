// Applications' notifications, sent on to the shell's notification server:
// the title, the body, the icon, the priority, and the buttons. A click runs
// the application's action: its own, through D-Bus, if it exports it,
// otherwise the portal tells it; with none, the application opens.

use std::cell::RefCell;
use std::collections::HashMap;
use std::rc::Rc;

use gio::prelude::*;
use glib::{Variant, VariantDict};

use crate::apps::{app_icon, app_name, icon_of, launch};
use crate::{OBJECT_PATH, PORTAL};

// The shell's notification server.
const NAME: &str = "org.freedesktop.Notifications";
const PATH: &str = "/org/freedesktop/Notifications";
const INTERFACE: &str = "org.freedesktop.Notifications";

/// An action of the application's: its name and its target, if any.
type Action = (String, Option<Variant>);

#[derive(Default)]
struct Sent {
    // The server's id of each, by the application and its own id; and the
    // application, its id, and the actions of each, by the server's.
    ids: HashMap<(String, String), u32>,
    actions: HashMap<u32, (String, String, HashMap<String, Action>)>,
    // The server's signals, followed while these are kept.
    subscriptions: Vec<gio::SignalSubscription>,
}

#[derive(Clone)]
pub struct Notifications {
    connection: gio::DBusConnection,
    sent: Rc<RefCell<Sent>>,
}

fn urgency(priority: &str) -> u8 {
    match priority {
        "low" => 0,
        "urgent" => 2,
        _ => 1,
    }
}

/// Markup as plain text: without its tags, its entities read.
fn plain(markup: &str) -> String {
    let mut text = String::new();
    let mut in_tag = false;
    for c in markup.chars() {
        match c {
            '<' => in_tag = true,
            '>' if in_tag => in_tag = false,
            c if !in_tag => text.push(c),
            _ => {}
        }
    }
    unescape(&text)
}

/// HTML's entities, by name or number, as the characters they stand for.
fn unescape(text: &str) -> String {
    let mut found = String::new();
    let mut rest = text;
    while let Some(start) = rest.find('&') {
        found.push_str(&rest[..start]);
        rest = &rest[start..];
        let entity = rest[1..].find(';').map(|end| &rest[1..=end]).filter(|e| e.len() <= 10);
        let character = entity.and_then(|e| match e {
            "amp" => Some('&'),
            "lt" => Some('<'),
            "gt" => Some('>'),
            "quot" => Some('"'),
            "apos" => Some('\''),
            "nbsp" => Some('\u{a0}'),
            _ => e
                .strip_prefix("#x")
                .or_else(|| e.strip_prefix("#X"))
                .map(|hex| u32::from_str_radix(hex, 16))
                .or_else(|| e.strip_prefix('#').map(str::parse))
                .and_then(Result::ok)
                .and_then(char::from_u32),
        });
        match (entity, character) {
            (Some(e), Some(c)) => {
                found.push(c);
                rest = &rest[e.len() + 2..];
            }
            _ => {
                found.push('&');
                rest = &rest[1..];
            }
        }
    }
    found + rest
}

impl Notifications {
    pub fn new(connection: &gio::DBusConnection) -> Self {
        let notifications = Notifications {
            connection: connection.clone(),
            sent: Rc::default(),
        };
        for signal in ["ActionInvoked", "NotificationClosed"] {
            let on = notifications.clone();
            let subscription = connection.subscribe_to_signal(
                Some(NAME),
                Some(INTERFACE),
                Some(signal),
                Some(PATH),
                None,
                gio::DBusSignalFlags::NONE,
                move |signal| on.on_signal(signal.signal_name, signal.parameters),
            );
            notifications.sent.borrow_mut().subscriptions.push(subscription);
        }
        notifications
    }

    pub fn on_method(
        &self,
        _: &gio::DBusConnection,
        method: &str,
        parameters: Variant,
        invocation: gio::DBusMethodInvocation,
    ) {
        let app_id = crate::request::arg(&parameters, 0);
        let id = crate::request::arg(&parameters, 1);
        if method == "AddNotification" {
            self.add(app_id, id, &parameters.child_value(2), &invocation);
        } else {
            self.remove(&app_id, &id);
        }
        invocation.return_value(None);
    }

    fn add(&self, app_id: String, id: String, notification: &Variant, invocation: &gio::DBusMethodInvocation) {
        let notification = VariantDict::new(Some(notification));
        let text = |key: &str| notification.lookup::<String>(key).ok().flatten().unwrap_or_default();
        let (icon, image) = notification
            .lookup_value("icon", None)
            .map(|i| icon_of(&i, invocation))
            .unwrap_or_default();
        // The server's actions: "default", for a click, and the buttons by
        // number; with each, the application's action and its target.
        let mut actions = HashMap::from([(
            "default".to_string(),
            (
                text("default-action"),
                notification.lookup_value("default-action-target", None),
            ),
        )]);
        let mut keys = vec!["default".to_string(), String::new()];
        if let Some(buttons) = notification.lookup_value("buttons", None) {
            for (i, button) in buttons.iter().enumerate() {
                let button = VariantDict::new(Some(&button));
                let label = button.lookup::<String>("label").ok().flatten();
                let action = button.lookup::<String>("action").ok().flatten();
                if let (Some(label), Some(action)) = (label, action) {
                    actions.insert(i.to_string(), (action, button.lookup_value("target", None)));
                    keys.extend([i.to_string(), label]);
                }
            }
        }
        let hints = VariantDict::new(None);
        hints.insert("desktop-entry", &app_id);
        hints.insert("urgency", urgency(&text("priority")));
        if !image.is_empty() {
            hints.insert("image-path", &image);
        }
        if !text("category").is_empty() {
            hints.insert("category", text("category"));
        }
        let body = if text("body").is_empty() {
            plain(&text("markup-body"))
        } else {
            text("body")
        };
        let replaces = self
            .sent
            .borrow()
            .ids
            .get(&(app_id.clone(), id.clone()))
            .copied()
            .unwrap_or(0);
        let icon = if icon.is_empty() { app_icon(&app_id) } else { icon };
        let call = (
            app_name(&app_id),
            replaces,
            icon,
            text("title"),
            body,
            keys,
            hints.end(),
            -1i32,
        )
            .to_variant();
        let sent = self.sent.clone();
        self.connection.call(
            Some(NAME),
            PATH,
            INTERFACE,
            "Notify",
            Some(&call),
            Some(glib::VariantTy::new("(u)").expect("a type")),
            gio::DBusCallFlags::NONE,
            -1,
            gio::Cancellable::NONE,
            move |reply| {
                let Some((server_id,)) = reply.ok().and_then(|r| r.get::<(u32,)>()) else {
                    return;
                };
                let mut sent = sent.borrow_mut();
                sent.ids.insert((app_id.clone(), id.clone()), server_id);
                sent.actions.insert(server_id, (app_id, id, actions));
            },
        );
    }

    fn remove(&self, app_id: &str, id: &str) {
        let mut sent = self.sent.borrow_mut();
        let Some(server_id) = sent.ids.remove(&(app_id.to_string(), id.to_string())) else {
            return;
        };
        sent.actions.remove(&server_id);
        self.connection.call(
            Some(NAME),
            PATH,
            INTERFACE,
            "CloseNotification",
            Some(&(server_id,).to_variant()),
            None,
            gio::DBusCallFlags::NONE,
            -1,
            gio::Cancellable::NONE,
            |_| {},
        );
    }

    fn on_signal(&self, signal: &str, parameters: &Variant) {
        let server_id = parameters.child_value(0).get::<u32>().unwrap_or(0);
        let mut sent = self.sent.borrow_mut();
        let Some((app_id, id, actions)) = sent.actions.get(&server_id).cloned() else {
            return;
        };
        if signal == "NotificationClosed" {
            sent.actions.remove(&server_id);
            let key = (app_id, id);
            if sent.ids.get(&key) == Some(&server_id) {
                sent.ids.remove(&key);
            }
        } else {
            drop(sent);
            let key = parameters.child_value(1).str().unwrap_or_default().to_string();
            let (action, target) = actions.get(&key).cloned().unwrap_or_default();
            self.invoke(&app_id, &id, &action, target);
        }
    }

    fn invoke(&self, app_id: &str, id: &str, action: &str, target: Option<Variant>) {
        if action.is_empty() {
            launch(app_id);
            return;
        }
        let parameter: Vec<Variant> = target.into_iter().collect();
        let tell = {
            let (connection, app_id, id, action) = (
                self.connection.clone(),
                app_id.to_string(),
                id.to_string(),
                action.to_string(),
            );
            let mut told = parameter.clone();
            told.push(VariantDict::new(None).end());
            move || {
                let values = Variant::array_from_iter_with_type(
                    glib::VariantTy::VARIANT,
                    told.iter().map(Variant::from_variant),
                );
                let signal = (app_id, id, action, values).to_variant();
                let _ = connection.emit_signal(
                    None,
                    OBJECT_PATH,
                    &format!("{PORTAL}Notification"),
                    "ActionInvoked",
                    Some(&signal),
                );
            }
        };
        let Some(name) = action.strip_prefix("app.").filter(|_| gio::dbus_is_name(app_id)) else {
            tell();
            return;
        };
        let path = format!("/{}", app_id.replace('.', "/").replace('-', "_"));
        let values =
            Variant::array_from_iter_with_type(glib::VariantTy::VARIANT, parameter.iter().map(Variant::from_variant));
        let call = (name, values, VariantDict::new(None).end()).to_variant();
        self.connection.call(
            Some(app_id),
            &path,
            "org.freedesktop.Application",
            "ActivateAction",
            Some(&call),
            None,
            gio::DBusCallFlags::NONE,
            -1,
            gio::Cancellable::NONE,
            move |reply| {
                if reply.is_err() {
                    tell();
                }
            },
        );
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn markup_is_read_as_plain_text() {
        assert_eq!(plain("<b>All</b> &amp; well"), "All & well");
        assert_eq!(
            plain("a &lt;tag&gt; &#169; &#xA9; &unknown; & b"),
            "a <tag> © © &unknown; & b"
        );
    }

    #[test]
    fn a_priority_is_the_servers_urgency() {
        assert_eq!(["low", "normal", "high", "urgent", ""].map(urgency), [0, 1, 1, 2, 1]);
    }
}
