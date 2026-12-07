// The shell's portal backend, which xdg-desktop-portal asks for everything an
// application needs from the desktop but screen sharing and global shortcuts
// (Hyprland's) and secrets (oo7's): opening and saving files, screenshots,
// opening a file or link with another application, permissions, the person's
// details, running in the background, launchers, the wallpaper,
// notifications, keeping the computer awake, and the settings applications
// follow (portals.conf). The shell shows what the person decides (the file
// chooser, the capture overlay, and the questions;
// shell/quickshell/services/portal/Portal.qml); each question goes to it over
// its socket in the runtime directory, as one JSON line naming the portal,
// and the answer comes back as one. Screenshots that the person does not
// pick, picking a color, notifications, which go to the shell's notification
// server, keeping awake, which logind does, and the settings need no
// question. D-Bus starts this on the first request (portal.dbus.service).
//
// All of it runs on GLib's main loop, on one thread.

mod apps;
mod capture;
mod files;
mod inhibit;
mod notifications;
mod questions;
mod request;
mod settings;
mod translations;

use std::path::PathBuf;

use gio::prelude::*;
use glib::Variant;

const BUS_NAME: &str = "org.freedesktop.impl.portal.desktop.shell";
pub const OBJECT_PATH: &str = "/org/freedesktop/portal/desktop";
pub const PORTAL: &str = "org.freedesktop.impl.portal.";

/// The desktop's folder in the runtime directory.
pub fn runtime() -> PathBuf {
    glib::user_runtime_dir().join("desktop")
}

/// The shell's socket, one for each Wayland display (shell/quickshell/services/portal/Portal.qml).
pub fn socket() -> PathBuf {
    runtime().join(format!(
        "portal-{}.sock",
        std::env::var("WAYLAND_DISPLAY").unwrap_or_default()
    ))
}

/// D-Bus arguments, by type, as introspection XML.
fn args(types: &[&str], out: bool) -> String {
    let direction = if out { "out" } else { "in" };
    types
        .iter()
        .map(|t| format!(r#"<arg type="{t}" direction="{direction}"/>"#))
        .collect()
}

fn introspection() -> String {
    // A question's handle, the application, and its window; and the answer.
    let asked = |more: &[&str]| args(&[&["o", "s", "s"], more].concat(), false);
    let answer = args(&["u", "a{sv}"], true);
    let version = r#"<property name="version" type="u" access="read"/>"#;
    format!(
        r#"<node>
  <interface name="{PORTAL}FileChooser">
    <method name="OpenFile">{open}{answer}</method>
    <method name="SaveFile">{open}{answer}</method>
  </interface>
  <interface name="{PORTAL}Screenshot">
    <method name="Screenshot">{options}{answer}</method>
    <method name="PickColor">{options}{answer}</method>
    {version}
  </interface>
  <interface name="{PORTAL}AppChooser">
    <method name="ChooseApplication">{choose}{answer}</method>
    <method name="UpdateChoices">{update}</method>
  </interface>
  <interface name="{PORTAL}Access">
    <method name="AccessDialog">{access}{answer}</method>
  </interface>
  <interface name="{PORTAL}Account">
    <method name="GetUserInformation">{options}{answer}</method>
  </interface>
  <interface name="{PORTAL}Background">
    <method name="GetAppState">{states}</method>
    <method name="NotifyBackground">{background}{answer}</method>
    <signal name="RunningApplicationsChanged"/>
  </interface>
  <interface name="{PORTAL}DynamicLauncher">
    <method name="PrepareInstall">{install}{answer}</method>
    <method name="RequestInstallToken">{token}{u}</method>
    <property name="SupportedLauncherTypes" type="u" access="read"/>
    {version}
  </interface>
  <interface name="{PORTAL}Inhibit">
    <method name="Inhibit">{inhibit}</method>
    <method name="CreateMonitor">{monitor}{u}</method>
    <method name="QueryEndResponse">{object}</method>
    <signal name="StateChanged">{state}</signal>
  </interface>
  <interface name="{PORTAL}Notification">
    <method name="AddNotification">{add}</method>
    <method name="RemoveNotification">{remove}</method>
    <signal name="ActionInvoked">{invoked}</signal>
    <property name="SupportedOptions" type="a{{sv}}" access="read"/>
    {version}
  </interface>
  <interface name="{PORTAL}Settings">
    <method name="ReadAll">{read_all}{all}</method>
    <method name="Read">{remove}{v}</method>
    <signal name="SettingChanged">{changed}</signal>
    {version}
  </interface>
  <interface name="{PORTAL}Wallpaper">
    <method name="SetWallpaperURI">{open}{u}</method>
  </interface>
  <interface name="{PORTAL}Request">
    <method name="Close"/>
  </interface>
  <interface name="{PORTAL}Session">
    <method name="Close"/>
    <signal name="Closed"/>
    {version}
  </interface>
</node>"#,
        open = asked(&["s", "a{sv}"]),
        options = asked(&["a{sv}"]),
        choose = asked(&["as", "a{sv}"]),
        update = args(&["o", "as"], false),
        access = asked(&["s", "s", "s", "a{sv}"]),
        states = args(&["a{sv}"], true),
        background = args(&["o", "s", "s"], false),
        install = asked(&["s", "v", "a{sv}"]),
        token = args(&["s", "a{sv}"], false),
        u = args(&["u"], true),
        inhibit = asked(&["u", "a{sv}"]),
        monitor = args(&["o", "o", "s", "s"], false),
        object = args(&["o"], false),
        state = args(&["o", "a{sv}"], true),
        add = args(&["s", "s", "a{sv}"], false),
        remove = args(&["s", "s"], false),
        invoked = args(&["s", "s", "s", "av"], true),
        read_all = args(&["as"], false),
        all = args(&["a{sa{sv}}"], true),
        v = args(&["v"], true),
        changed = args(&["s", "s", "v"], true),
    )
}

thread_local! {
    static NODE: gio::DBusNodeInfo = gio::DBusNodeInfo::for_xml(&introspection()).expect("the portal's interfaces");
}

/// One of the portal's interfaces, by its name after PORTAL.
pub fn interface(name: &str) -> gio::DBusInterfaceInfo {
    NODE.with(|node| node.lookup_interface(&format!("{PORTAL}{name}")))
        .expect("a portal interface")
}

/// The interfaces' properties.
pub fn property(interface: &str, name: &str) -> Variant {
    match (interface.trim_start_matches(PORTAL), name) {
        ("Screenshot", "version") => 2u32.to_variant(),
        // Applications and web applications.
        ("DynamicLauncher", "SupportedLauncherTypes") => 3u32.to_variant(),
        ("DynamicLauncher", "version") => 1u32.to_variant(),
        ("Notification", "SupportedOptions") => glib::VariantDict::new(None).end(),
        ("Notification", "version") => 2u32.to_variant(),
        ("Settings", "version") => 2u32.to_variant(),
        ("Session", "version") => 1u32.to_variant(),
        _ => 0u32.to_variant(),
    }
}

/// A portal's methods: the connection, the method's name, its parameters,
/// and the call to answer.
type Handler = Box<dyn Fn(&gio::DBusConnection, &str, Variant, gio::DBusMethodInvocation)>;

fn on_bus(connection: gio::DBusConnection) {
    let notifications = notifications::Notifications::new(&connection);
    let settings = settings::Settings::new(&connection);
    let portals: Vec<(&str, Handler)> = vec![
        ("FileChooser", Box::new(files::file_chooser)),
        ("Screenshot", Box::new(capture::screenshot)),
        ("AppChooser", Box::new(questions::app_chooser)),
        ("Access", Box::new(questions::access)),
        ("Account", Box::new(questions::account)),
        ("Background", Box::new(questions::background)),
        ("DynamicLauncher", Box::new(questions::dynamic_launcher)),
        ("Inhibit", Box::new(inhibit::inhibit)),
        ("Wallpaper", Box::new(questions::wallpaper)),
        (
            "Notification",
            Box::new(move |c, m, p, i| notifications.on_method(c, m, p, i)),
        ),
        ("Settings", Box::new(move |c, m, p, i| settings.on_method(c, m, p, i))),
    ];
    for (name, handler) in portals {
        let registered = connection
            .register_object(OBJECT_PATH, &interface(name))
            .method_call(move |connection, _, _, _, method, parameters, invocation| {
                handler(&connection, method, parameters, invocation)
            })
            .property(|_, _, _, interface, name| property(interface, name))
            .build();
        if let Err(error) = registered {
            eprintln!("portal: {name}: {error}");
        }
    }
    questions::watch_windows(&connection);
}

fn main() {
    let main_loop = glib::MainLoop::new(None, false);
    let quit = main_loop.clone();
    let _owner = gio::bus_own_name(
        gio::BusType::Session,
        BUS_NAME,
        gio::BusNameOwnerFlags::NONE,
        |connection, _| on_bus(connection),
        |_, _| {},
        move |_, _| quit.quit(),
    );
    main_loop.run();
}
