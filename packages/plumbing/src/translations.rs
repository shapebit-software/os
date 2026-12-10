// A program's words in the person's language: gettext's .mo catalogs, from
// /usr/share/locale/<lang>/LC_MESSAGES/shapebit-<package>.mo, the domain named
// as the package's RPM, as
// shapebit.translations (packages/language) reads them for the Python helpers.
//
// The language is the one Settings chose, read from its language.conf at each
// call, so that a service follows a change at once; that file with no
// language in it says the system's (/etc/locale.conf); without that file, the
// environment's. A message without a translation stays in English.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Mutex;

const LOCALE: &str = "/usr/share/locale";
// A package's domain: its RPM's name.
const PREFIX: &str = "shapebit-";
const SYSTEM: &str = "/etc/locale.conf";
// Where gettext looks, first first.
const KEYS: [&str; 4] = ["LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"];

/// The person's languages, first first, as Settings chose them.
pub fn current() -> Vec<String> {
    let environment: HashMap<String, String> = std::env::vars().collect();
    languages(&environment, Path::new(SYSTEM))
}

/// A file of NAME=value lines, or None without it.
fn read(path: &Path) -> Option<HashMap<String, String>> {
    let text = std::fs::read_to_string(path).ok()?;
    Some(
        text.lines()
            .filter(|line| line.contains('=') && !line.starts_with('#'))
            .filter_map(|line| line.split_once('='))
            .map(|(key, value)| (key.trim().to_string(), value.trim().trim_matches('"').to_string()))
            .collect(),
    )
}

/// What Settings > Language & Region wrote, or else the system's, or None
/// without it (packages/language/shell-extension/locales.js).
fn chosen(environment: &HashMap<String, String>, system: &Path) -> Option<HashMap<String, String>> {
    let config = match environment.get("XDG_CONFIG_HOME").filter(|c| !c.is_empty()) {
        Some(config) => PathBuf::from(config),
        None => Path::new(environment.get("HOME").map_or("/", String::as_str)).join(".config"),
    };
    let settings = read(&config.join("environment.d/language.conf"));
    match settings {
        Some(settings) if settings.is_empty() => Some(read(system).unwrap_or_default()),
        settings => settings,
    }
}

/// The person's languages, first first, up to English, which needs no
/// catalog: such as ["bg_BG.UTF-8", "bg"].
pub fn languages(environment: &HashMap<String, String>, system: &Path) -> Vec<String> {
    let mut values: HashMap<&str, String> = KEYS
        .iter()
        .map(|key| (*key, environment.get(*key).cloned().unwrap_or_default()))
        .collect();
    if let Some(settings) = chosen(environment, system) {
        for key in ["LANGUAGE", "LC_MESSAGES", "LANG"] {
            values.insert(key, settings.get(key).cloned().unwrap_or_default());
        }
    }
    let locale = [&values["LC_ALL"], &values["LC_MESSAGES"], &values["LANG"]]
        .into_iter()
        .find(|value| !value.is_empty())
        .cloned()
        .unwrap_or_default();
    // gettext ignores LANGUAGE under the C locale.
    if locale.is_empty() || locale == "C" || locale == "POSIX" || locale.starts_with("C.") {
        return Vec::new();
    }
    // LANGUAGE, when set, is the whole list.
    let names: Vec<&str> = if values["LANGUAGE"].is_empty() {
        vec![locale.as_str()]
    } else {
        values["LANGUAGE"].split(':').collect()
    };
    let mut order: Vec<String> = Vec::new();
    for name in names {
        let language = name.split('.').next().unwrap_or("").split('_').next().unwrap_or("");
        if ["en", "C", "POSIX"].contains(&language) {
            break;
        }
        if !name.is_empty() && !order.iter().any(|o| o == name) {
            order.push(name.to_string());
        }
    }
    order
}

/// The folders gettext tries for a language, most precise first: such as
/// bg_BG.UTF-8, bg_BG, bg.
fn variants(name: &str) -> Vec<String> {
    let (rest, modifier) = name.split_once('@').map_or((name, ""), |(r, m)| (r, m));
    let base = rest.split('.').next().unwrap_or(rest);
    let language = base.split('_').next().unwrap_or(base);
    let modifier = if modifier.is_empty() {
        String::new()
    } else {
        format!("@{modifier}")
    };
    let mut found: Vec<String> = Vec::new();
    for candidate in [
        name.to_string(),
        format!("{base}{modifier}"),
        base.to_string(),
        language.to_string(),
    ] {
        if !found.contains(&candidate) {
            found.push(candidate);
        }
    }
    found
}

/// A catalog's translations, by message.
fn catalog(path: &Path) -> Option<HashMap<String, String>> {
    let data = std::fs::read(path).ok()?;
    let word = |at: usize, big: bool| -> Option<usize> {
        let bytes: [u8; 4] = data.get(at..at + 4)?.try_into().ok()?;
        Some(if big {
            u32::from_be_bytes(bytes)
        } else {
            u32::from_le_bytes(bytes)
        } as usize)
    };
    let big = match word(0, false)? {
        0x950412de => false,
        0xde120495 => true,
        _ => return None,
    };
    let (count, originals, translations) = (word(8, big)?, word(12, big)?, word(16, big)?);
    let text = |table: usize, i: usize| -> Option<&str> {
        let (length, offset) = (word(table + i * 8, big)?, word(table + i * 8 + 4, big)?);
        std::str::from_utf8(data.get(offset..offset + length)?).ok()
    };
    let mut found = HashMap::new();
    for i in 0..count {
        // A plural's message is its singular, NUL, its plural; so are its
        // translations, of which the first is the singular's.
        let message = text(originals, i)?.split('\0').next().unwrap_or("");
        let translation = text(translations, i)?.split('\0').next().unwrap_or("");
        if !message.is_empty() && !translation.is_empty() {
            found.insert(message.to_string(), translation.to_string());
        }
    }
    Some(found)
}

/// A program's messages, in the language of the moment: kept in a static,
/// such as `static WORDS: LazyLock<Translator> = LazyLock::new(|| Translator::new("portal"))`.
pub struct Translator {
    domain: String,
    folder: PathBuf,
    system: PathBuf,
    loaded: Mutex<HashMap<Vec<String>, Vec<HashMap<String, String>>>>,
}

impl Translator {
    /// The installed catalogs of PACKAGE.
    pub fn new(package: &str) -> Self {
        Translator::from(package, Path::new(LOCALE), Path::new(SYSTEM))
    }

    /// PACKAGE's catalogs in FOLDER, with SYSTEM as the system's language.
    pub fn from(package: &str, folder: &Path, system: &Path) -> Self {
        Translator {
            domain: format!("{PREFIX}{package}"),
            folder: folder.to_path_buf(),
            system: system.to_path_buf(),
            loaded: Mutex::default(),
        }
    }

    /// MESSAGE in the language of the moment, as this process's environment
    /// and Settings say.
    pub fn tr(&self, message: &str) -> String {
        self.gettext(message, &std::env::vars().collect())
    }

    pub fn gettext(&self, message: &str, environment: &HashMap<String, String>) -> String {
        let order = languages(environment, &self.system);
        let mut loaded = self.loaded.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
        let catalogs = loaded.entry(order.clone()).or_insert_with(|| {
            let file = format!("{}.mo", self.domain);
            order
                .iter()
                .flat_map(|name| variants(name))
                .filter_map(|folder| catalog(&self.folder.join(folder).join("LC_MESSAGES").join(&file)))
                .collect()
        });
        catalogs
            .iter()
            .find_map(|c| c.get(message))
            .cloned()
            .unwrap_or_else(|| message.to_string())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn environment(pairs: &[(&str, &str)]) -> HashMap<String, String> {
        pairs.iter().map(|(k, v)| (k.to_string(), v.to_string())).collect()
    }

    fn folder(name: &str) -> PathBuf {
        let path = std::env::temp_dir().join(format!("plumbing-translations-{}-{name}", std::process::id()));
        let _ = std::fs::remove_dir_all(&path);
        std::fs::create_dir_all(&path).unwrap();
        path
    }

    fn settings(config: &Path, text: &str) {
        std::fs::create_dir_all(config.join("environment.d")).unwrap();
        std::fs::write(config.join("environment.d/language.conf"), text).unwrap();
    }

    /// A catalog as msgfmt writes it, little-endian, without a hash table.
    fn mo(entries: &[(&str, &str)]) -> Vec<u8> {
        let mut entries = entries.to_vec();
        entries.sort();
        let header = 28 + entries.len() * 16;
        let mut strings = Vec::new();
        let (mut originals, mut translations) = (Vec::new(), Vec::new());
        for (table, pick) in [(&mut originals, 0), (&mut translations, 1)] {
            for entry in &entries {
                let text = if pick == 0 { entry.0 } else { entry.1 };
                table.push((text.len() as u32, (header + strings.len()) as u32));
                strings.extend_from_slice(text.as_bytes());
                strings.push(0);
            }
        }
        let n = entries.len() as u32;
        let mut data = Vec::new();
        for word in [0x950412de, 0, n, 28, 28 + n * 8, 0, header as u32] {
            data.extend_from_slice(&u32::to_le_bytes(word));
        }
        for (length, offset) in originals.into_iter().chain(translations) {
            data.extend_from_slice(&length.to_le_bytes());
            data.extend_from_slice(&offset.to_le_bytes());
        }
        data.extend(strings);
        data
    }

    #[test]
    fn the_environments_languages_come_first_and_stop_at_english() {
        let home = folder("environment");
        let home = home.to_str().unwrap();
        let none = Path::new("/nonexistent");
        let languages =
            |pairs: &[(&str, &str)]| languages(&environment(&[&[("XDG_CONFIG_HOME", home)], pairs].concat()), none);
        assert_eq!(
            languages(&[("LANG", "bg_BG.UTF-8"), ("LANGUAGE", "bg_BG:bg:en:pl")]),
            ["bg_BG", "bg"]
        );
        assert_eq!(languages(&[("LANG", "en_US.UTF-8"), ("LANGUAGE", "pl")]), ["pl"]);
        assert!(languages(&[("LANG", "en_US.UTF-8")]).is_empty());
        assert_eq!(languages(&[("LANG", "pl_PL.UTF-8")]), ["pl_PL.UTF-8"]);
    }

    #[test]
    fn the_c_locale_is_english_whatever_language_says() {
        let home = folder("c");
        let home = home.to_str().unwrap();
        let none = Path::new("/nonexistent");
        let c = environment(&[("XDG_CONFIG_HOME", home), ("LANG", "C.UTF-8"), ("LANGUAGE", "pl")]);
        assert!(languages(&c, none).is_empty());
        let all = environment(&[("XDG_CONFIG_HOME", home), ("LC_ALL", "C"), ("LANG", "pl_PL.UTF-8")]);
        assert!(languages(&all, none).is_empty());
    }

    #[test]
    fn settings_choice_wins_over_the_environment_of_sign_in() {
        let config = folder("settings");
        let system = config.join("locale.conf");
        let signed_in = environment(&[
            ("XDG_CONFIG_HOME", config.to_str().unwrap()),
            ("LANG", "bg_BG.UTF-8"),
            ("LANGUAGE", "bg:en"),
        ]);
        settings(
            &config,
            "# Settings > Language & Region\nLANG=pl_PL.UTF-8\nLC_MESSAGES=pl_PL.UTF-8\nLANGUAGE=pl_PL:pl:en\n",
        );
        assert_eq!(languages(&signed_in, &system), ["pl_PL", "pl"]);
        // Only the comment: the system's language, not the one of sign-in.
        settings(&config, "# Settings > Language & Region\n");
        std::fs::write(&system, "LANG=\"fr_FR.UTF-8\"\n").unwrap();
        assert_eq!(languages(&signed_in, &system), ["fr_FR.UTF-8"]);
        std::fs::remove_file(&system).unwrap();
        assert!(languages(&signed_in, &system).is_empty());
    }

    #[test]
    fn a_program_follows_the_language_chosen_while_it_runs() {
        let root = folder("follows");
        let catalogs = root.join("locale/pl/LC_MESSAGES");
        std::fs::create_dir_all(&catalogs).unwrap();
        let entries = [
            ("", "Content-Type: text/plain; charset=UTF-8\n"),
            ("Remove {name}", "Usuń {name}"),
            ("{n} file\0{n} files", "{n} plik\0{n} pliki\0{n} plików"),
        ];
        std::fs::write(catalogs.join("shapebit-demo.mo"), mo(&entries)).unwrap();
        let config = root.join("config");
        let translator = Translator::from("demo", &root.join("locale"), Path::new("/nonexistent"));
        let signed_in = environment(&[("XDG_CONFIG_HOME", config.to_str().unwrap()), ("LANG", "en_US.UTF-8")]);
        assert_eq!(translator.gettext("Remove {name}", &signed_in), "Remove {name}");
        settings(
            &config,
            "LANG=pl_PL.UTF-8\nLC_MESSAGES=pl_PL.UTF-8\nLANGUAGE=pl_PL:pl:en\n",
        );
        assert_eq!(translator.gettext("Remove {name}", &signed_in), "Usuń {name}");
        assert_eq!(translator.gettext("{n} file", &signed_in), "{n} plik");
        // Untranslated: English.
        assert_eq!(translator.gettext("Cancel", &signed_in), "Cancel");
    }

    #[test]
    fn a_language_is_looked_for_from_the_most_precise_folder() {
        assert_eq!(variants("bg_BG.UTF-8"), ["bg_BG.UTF-8", "bg_BG", "bg"]);
        assert_eq!(
            variants("sr_RS.UTF-8@latin"),
            ["sr_RS.UTF-8@latin", "sr_RS@latin", "sr_RS", "sr"]
        );
        assert_eq!(variants("pl"), ["pl"]);
    }
}
