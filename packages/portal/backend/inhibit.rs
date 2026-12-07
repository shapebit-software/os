// Keeping the screen from locking, or the computer from sleeping, until the
// application's request closes: logind holds them back, and hypridle follows
// it (shell/quickshell/services/devices/Idle.qml). Logging out and switching
// users the shell does not hold back; it asks first.
//
// And the session's state, for an application that follows it: running, and
// not locked, as far as it is told; the desktop does not ask applications
// before the session ends.

use std::cell::RefCell;
use std::os::fd::OwnedFd;
use std::rc::Rc;

use gio::prelude::*;
use glib::Variant;

use crate::apps::app_name;
use crate::request::{self, CHOSEN};
use crate::{OBJECT_PATH, PORTAL, interface, property};

// The portal's flags, and what logind holds back for each.
const HOLDS: [(u32, &str); 2] = [(4, "sleep"), (8, "idle")];

/// logind's inhibitor: its file, which holds it back while it is open.
fn hold(what: &str, who: &str, why: &str) -> Option<OwnedFd> {
    let bus = gio::bus_get_sync(gio::BusType::System, gio::Cancellable::NONE).ok()?;
    let (reply, fds) = bus
        .call_with_unix_fd_list_sync(
            Some("org.freedesktop.login1"),
            "/org/freedesktop/login1",
            "org.freedesktop.login1.Manager",
            "Inhibit",
            Some(&(what, who, why, "block").to_variant()),
            Some(glib::VariantTy::new("(h)").expect("a type")),
            gio::DBusCallFlags::NONE,
            -1,
            gio::UnixFDList::NONE,
            gio::Cancellable::NONE,
        )
        .ok()?;
    let (handle,) = reply.get::<(glib::variant::Handle,)>()?;
    fds?.get(handle.0).ok()
}

/// The object at `handle`, with `interface`'s Close that unregisters it,
/// running `closed` first.
fn closable(connection: &gio::DBusConnection, handle: &str, name: &str, closed: impl Fn() + 'static) {
    let registration: Rc<RefCell<Option<gio::RegistrationId>>> = Rc::default();
    let unregister = registration.clone();
    let registered = connection
        .register_object(handle, &interface(name))
        .method_call(move |connection, _, _, _, _, _, invocation| {
            invocation.return_value(None);
            closed();
            if let Some(id) = unregister.borrow_mut().take() {
                let _ = connection.unregister_object(id);
            }
        })
        .property(|_, _, _, interface, name| property(interface, name))
        .build()
        .ok();
    *registration.borrow_mut() = registered;
}

pub fn inhibit(
    connection: &gio::DBusConnection,
    method: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    match method {
        "Inhibit" => {
            let handle = request::arg(&parameters, 0);
            let flags = parameters.child_value(3).get::<u32>().unwrap_or(0);
            let reason = request::text(&request::options(&parameters, 4), "reason");
            let what: Vec<&str> = HOLDS
                .iter()
                .filter(|(flag, _)| flags & flag != 0)
                .map(|(_, w)| *w)
                .collect();
            let held = if what.is_empty() {
                None
            } else {
                hold(&what.join(":"), &app_name(&request::arg(&parameters, 1)), &reason)
            };
            let held = RefCell::new(held);
            closable(connection, &handle, "Request", move || drop(held.borrow_mut().take()));
            invocation.return_value(None);
        }
        "CreateMonitor" => {
            let session = request::arg(&parameters, 1);
            closable(connection, &session, "Session", || {});
            let state = glib::VariantDict::new(None);
            state.insert("screensaver-active", false);
            state.insert("session-state", 1u32);
            let signal = (
                glib::variant::ObjectPath::try_from(session).expect("a session's path"),
                state.end(),
            )
                .to_variant();
            let connection = connection.clone();
            glib::idle_add_local_once(move || {
                let _ = connection.emit_signal(
                    None,
                    OBJECT_PATH,
                    &format!("{PORTAL}Inhibit"),
                    "StateChanged",
                    Some(&signal),
                );
            });
            invocation.return_value(Some(&(CHOSEN,).to_variant()));
        }
        _ => invocation.return_value(None),
    }
}
