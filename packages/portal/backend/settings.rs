// The settings applications follow: GNOME's, which GTK applications read,
// such as the window buttons (window-buttons.gschema.override), with its
// fonts as families (concrete_font); and the appearance: the color scheme,
// contrast, and motion, from GNOME's, and the shell's accent.

use std::cell::RefCell;
use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};
use std::rc::Rc;

use gio::prelude::*;
use glib::Variant;
use serde_json::{Map, Value};

use crate::{OBJECT_PATH, PORTAL};

const APPEARANCE: &str = "org.freedesktop.appearance";
const INTERFACE: &str = "org.gnome.desktop.interface";
// GNOME's fonts, which name roles (packages/fonts), and the roles' names.
const FONT_KEYS: [&str; 3] = ["font-name", "document-font-name", "monospace-font-name"];
const FONT_ROLES: [&str; 5] = ["system-ui", "sans-serif", "sans", "serif", "monospace"];

/// The shell's settings: the person's changes over its defaults, which the
/// shell keeps (services/preferences/SettingsFile.qml).
fn shell_settings_path() -> PathBuf {
    glib::user_config_dir().join("shapebit").join("shell.json")
}

/// The person's fonts, which Settings writes (packages/fonts/shell-extension/Fonts.qml).
fn chosen_fonts_path() -> PathBuf {
    glib::user_config_dir()
        .join("fontconfig")
        .join("conf.d")
        .join("50-chosen-fonts.conf")
}

/// A color from OKLCH as sRGB, as Themes makes them (/usr/lib64/qt6/qml/ShapeBit/Themes)
/// and packages/themes/schema/resolve.py; test_backend.py checks they agree.
fn oklch(l: f64, c: f64, h: f64) -> (f64, f64, f64) {
    let (a, b) = (c * h.to_radians().cos(), c * h.to_radians().sin());
    let l_ = (l + 0.3963377774 * a + 0.2158037573 * b).powi(3);
    let m_ = (l - 0.1055613458 * a - 0.0638541728 * b).powi(3);
    let s_ = (l - 0.0894841775 * a - 1.2914855480 * b).powi(3);
    let gamma = |x: f64| {
        let x = x.clamp(0.0, 1.0);
        if x <= 0.0031308 {
            12.92 * x
        } else {
            1.055 * x.powf(1.0 / 2.4) - 0.055
        }
    };
    (
        gamma(4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_),
        gamma(-1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_),
        gamma(-0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_),
    )
}

fn json_file(path: &Path) -> Option<Value> {
    serde_json::from_str(&std::fs::read_to_string(path).ok()?).ok()
}

/// The first of the system's data folders that has `name`: /usr/share in the image.
fn system_data(name: &str) -> Option<PathBuf> {
    glib::system_data_dirs()
        .into_iter()
        .map(|folder| folder.join(name))
        .find(|path| path.is_file())
}

/// The shell's settings: shapebit/shell/defaults.json, with the person's
/// changes over it.
fn shell_settings() -> Map<String, Value> {
    let mut chosen = Map::new();
    let defaults = system_data("shapebit/shell/defaults.json");
    for path in defaults.into_iter().chain([shell_settings_path()]) {
        if let Some(Value::Object(values)) = json_file(&path) {
            chosen.extend(values);
        }
    }
    chosen
}

/// The shell's accent (Settings.accent), as Themes.accent makes it, from the
/// desktop's palette; with no palette, none, which applications read as
/// unset.
fn accent_color() -> (f64, f64, f64) {
    let palette = system_data("shapebit/themes/palette.json").and_then(|p| json_file(&p));
    let Some(accents) = palette.as_ref().and_then(|p| p.get("accents")) else {
        return (-1.0, -1.0, -1.0);
    };
    let numbers = |value: Option<&Value>| -> Vec<f64> {
        value
            .and_then(Value::as_array)
            .map(|a| a.iter().filter_map(Value::as_f64).collect())
            .unwrap_or_default()
    };
    let chosen = shell_settings();
    let default = accents.get("default").and_then(Value::as_str).unwrap_or("");
    let accent = chosen.get("accent").and_then(Value::as_str).unwrap_or(default);
    let lch = if accent == "Custom" {
        let mut custom = numbers(accents.get("custom"));
        custom.push(chosen.get("accentHue").and_then(Value::as_f64).unwrap_or(25.0));
        custom
    } else {
        let presets = accents.get("presets");
        numbers(
            presets
                .and_then(|p| p.get(accent))
                .or_else(|| presets.and_then(|p| p.get(default))),
        )
    };
    match lch[..] {
        [l, c, h, ..] => oklch(l, c, h),
        _ => (-1.0, -1.0, -1.0),
    }
}

/// A font as GNOME's settings write it, such as "system-ui 11", with a role's
/// name as the family fontconfig finds for it (`find`), the person's choice
/// first, such as "IBM Plex Sans 11": Flatpak applications have the
/// computer's fonts but not its rules.
fn concrete_font(description: &str, find: impl Fn(&str) -> String) -> String {
    let (mut family, mut size) = description.rsplit_once(' ').unwrap_or(("", description));
    let numeric = !size.is_empty()
        && size.chars().all(|c| c.is_ascii_digit() || c == '.')
        && size.matches('.').count() <= 1
        && size != ".";
    if family.is_empty() || !numeric {
        (family, size) = (description, "");
    }
    if !FONT_ROLES.contains(&family.to_lowercase().as_str()) {
        return description.to_string();
    }
    // fc-match reads "a-b" as the family a at size b.
    let found = find(&family.replace('-', "\\-"));
    if found.is_empty() {
        description.to_string()
    } else {
        format!("{found} {size}").trim().to_string()
    }
}

/// The family fontconfig finds for a pattern.
fn fc_match(pattern: &str) -> String {
    std::process::Command::new("fc-match")
        .args(["-f", "%{family[0]}", pattern])
        .output()
        .map(|out| String::from_utf8_lossy(&out.stdout).trim().to_string())
        .unwrap_or_default()
}

struct State {
    connection: gio::DBusConnection,
    gnome: BTreeMap<String, gio::Settings>,
    appearance: HashMap<String, Variant>,
    _monitors: Vec<gio::FileMonitor>,
}

#[derive(Clone)]
pub struct Settings(Rc<RefCell<State>>);

fn has_key(settings: &gio::Settings, key: &str) -> bool {
    settings.settings_schema().is_some_and(|s| s.has_key(key))
}

impl Settings {
    pub fn new(connection: &gio::DBusConnection) -> Self {
        let ids = gio::SettingsSchemaSource::default()
            .map(|s| s.list_schemas(true).0)
            .unwrap_or_default();
        let gnome: BTreeMap<String, gio::Settings> = ids
            .iter()
            .filter(|i| {
                i.starts_with("org.gnome.desktop.") || i.as_str() == "org.gnome.settings-daemon.plugins.xsettings"
            })
            .map(|i| (i.to_string(), gio::Settings::new(i)))
            .collect();
        let settings = Settings(Rc::new(RefCell::new(State {
            connection: connection.clone(),
            gnome,
            appearance: HashMap::new(),
            _monitors: Vec::new(),
        })));
        let appearance = settings.read_appearance();
        settings.0.borrow_mut().appearance = appearance;
        for (namespace, gsettings) in settings.0.borrow().gnome.iter() {
            let (on, namespace) = (settings.clone(), namespace.clone());
            gsettings.connect_changed(None, move |_, key| {
                on.changed(&namespace, key, on.value(&namespace, key));
                on.appearance_changed();
            });
        }
        // The folders may not be there yet, before the shell's first start.
        let watch = |path: PathBuf, then: fn(&Settings)| -> Option<gio::FileMonitor> {
            std::fs::create_dir_all(path.parent()?).ok()?;
            let monitor = gio::File::for_path(&path)
                .monitor_file(gio::FileMonitorFlags::WATCH_MOVES, gio::Cancellable::NONE)
                .ok()?;
            let on = settings.clone();
            monitor.connect_changed(move |_, _, _, _| then(&on));
            Some(monitor)
        };
        let monitors = [
            watch(shell_settings_path(), Settings::appearance_changed),
            watch(chosen_fonts_path(), Settings::fonts_changed),
        ];
        settings.0.borrow_mut()._monitors = monitors.into_iter().flatten().collect();
        settings
    }

    fn flag(&self, namespace: &str, key: &str) -> Option<bool> {
        let state = self.0.borrow();
        let settings = state.gnome.get(namespace)?;
        has_key(settings, key).then(|| settings.boolean(key))
    }

    fn read_appearance(&self) -> HashMap<String, Variant> {
        // No preference, dark, or light, as GNOME's names them in order.
        let scheme = {
            let state = self.0.borrow();
            state
                .gnome
                .get(INTERFACE)
                .filter(|s| has_key(s, "color-scheme"))
                .map_or(0, |s| s.enum_("color-scheme") as u32)
        };
        let contrast = u32::from(
            self.flag("org.gnome.desktop.a11y.interface", "high-contrast")
                .unwrap_or(false),
        );
        let reduced = u32::from(self.flag(INTERFACE, "enable-animations") == Some(false));
        HashMap::from([
            ("color-scheme".to_string(), scheme.to_variant()),
            ("accent-color".to_string(), accent_color().to_variant()),
            ("contrast".to_string(), contrast.to_variant()),
            ("reduced-motion".to_string(), reduced.to_variant()),
        ])
    }

    fn value(&self, namespace: &str, key: &str) -> Variant {
        let value = self.0.borrow().gnome[namespace].value(key);
        if namespace == INTERFACE && FONT_KEYS.contains(&key) {
            return concrete_font(value.str().unwrap_or_default(), fc_match).to_variant();
        }
        value
    }

    fn namespaces(&self) -> BTreeMap<String, HashMap<String, Variant>> {
        let keys: Vec<(String, Vec<String>)> = self
            .0
            .borrow()
            .gnome
            .iter()
            .map(|(ns, s)| {
                (
                    ns.clone(),
                    s.settings_schema()
                        .map(|s| s.list_keys())
                        .unwrap_or_default()
                        .iter()
                        .map(|k| k.to_string())
                        .collect(),
                )
            })
            .collect();
        let mut found: BTreeMap<String, HashMap<String, Variant>> = keys
            .into_iter()
            .map(|(ns, keys)| {
                let values = keys.iter().map(|key| (key.clone(), self.value(&ns, key))).collect();
                (ns, values)
            })
            .collect();
        found.insert(APPEARANCE.to_string(), self.0.borrow().appearance.clone());
        found
    }

    pub fn on_method(
        &self,
        _: &gio::DBusConnection,
        method: &str,
        parameters: Variant,
        invocation: gio::DBusMethodInvocation,
    ) {
        let found = self.namespaces();
        if method == "ReadAll" {
            let patterns = parameters.child_value(0).get::<Vec<String>>().unwrap_or_default();
            let wanted = |ns: &str| {
                patterns.is_empty()
                    || patterns.iter().any(|p| {
                        p.is_empty() || ns == p || p.strip_suffix('*').is_some_and(|prefix| ns.starts_with(prefix))
                    })
            };
            let all: HashMap<String, HashMap<String, Variant>> =
                found.into_iter().filter(|(ns, _)| wanted(ns)).collect();
            invocation.return_value(Some(&(all,).to_variant()));
            return;
        }
        let namespace = crate::request::arg(&parameters, 0);
        let key = crate::request::arg(&parameters, 1);
        match found.get(&namespace).and_then(|values| values.get(&key)) {
            Some(value) => invocation.return_value(Some(&(value.clone(),).to_variant())),
            None => invocation.return_dbus_error(
                "org.freedesktop.portal.Error.NotFound",
                &format!("No {namespace} {key}"),
            ),
        }
    }

    fn changed(&self, namespace: &str, key: &str, value: Variant) {
        let signal = (namespace, key, value).to_variant();
        let connection = self.0.borrow().connection.clone();
        let _ = connection.emit_signal(
            None,
            OBJECT_PATH,
            &format!("{PORTAL}Settings"),
            "SettingChanged",
            Some(&signal),
        );
    }

    fn fonts_changed(&self) {
        let keys: Vec<&str> = {
            let state = self.0.borrow();
            let Some(interface) = state.gnome.get(INTERFACE) else {
                return;
            };
            FONT_KEYS.into_iter().filter(|key| has_key(interface, key)).collect()
        };
        for key in keys {
            self.changed(INTERFACE, key, self.value(INTERFACE, key));
        }
    }

    fn appearance_changed(&self) {
        let appearance = self.read_appearance();
        let before = std::mem::replace(&mut self.0.borrow_mut().appearance, appearance.clone());
        let mut keys: Vec<&String> = appearance.keys().collect();
        keys.sort();
        for key in keys {
            if before.get(key) != appearance.get(key) {
                self.changed(APPEARANCE, key, appearance[key].clone());
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// concrete_font, with fontconfig answering from `matches`, and the
    /// patterns it was asked.
    fn concrete(description: &str, matches: &[(&str, &str)], asked: &RefCell<Vec<String>>) -> String {
        concrete_font(description, |pattern| {
            asked.borrow_mut().push(pattern.to_string());
            matches
                .iter()
                .find(|(p, _)| *p == pattern)
                .map(|(_, f)| f.to_string())
                .unwrap_or_default()
        })
    }

    #[test]
    fn a_role_is_the_family_fontconfig_finds_with_its_size() {
        let asked = RefCell::default();
        let matches = [("system\\-ui", "IBM Plex Sans"), ("monospace", "IBM Plex Mono")];
        assert_eq!(concrete("system-ui 11", &matches, &asked), "IBM Plex Sans 11");
        assert_eq!(concrete("monospace 10.5", &matches, &asked), "IBM Plex Mono 10.5");
        // fc-match reads "a-b" as the family a at size b.
        assert_eq!(*asked.borrow(), ["system\\-ui", "monospace"]);
    }

    #[test]
    fn a_family_is_kept_as_it_is() {
        let asked = RefCell::default();
        assert_eq!(concrete("Adwaita Sans 11", &[], &asked), "Adwaita Sans 11");
        assert!(asked.borrow().is_empty());
    }

    #[test]
    fn a_role_fontconfig_finds_nothing_for_is_kept() {
        assert_eq!(concrete("serif 12", &[], &RefCell::default()), "serif 12");
        assert_eq!(
            concrete("monospace", &[("monospace", "IBM Plex Mono")], &RefCell::default()),
            "IBM Plex Mono"
        );
    }

    #[test]
    fn an_accent_is_srgb_as_themes_makes_it() {
        let (r, g, b) = oklch(1.0, 0.0, 0.0);
        assert!((r - 1.0).abs() < 1e-6 && (g - 1.0).abs() < 1e-6 && (b - 1.0).abs() < 1e-6);
        assert_eq!(oklch(0.0, 0.0, 0.0), (0.0, 0.0, 0.0));
    }
}
