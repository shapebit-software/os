// Opening and saving files: the shell's file chooser.

use std::collections::{BTreeSet, HashMap};

use glib::prelude::*;
use glib::{Variant, VariantDict};
use serde_json::{Value, json};

use crate::request::{self, CANCELLED, CHOSEN, ENDED, Request, Results};

const MIME_GLOBS: &str = "/usr/share/mime/globs2";

/// A filter: its name, and its rules, each a kind (0, a pattern; 1, a MIME
/// type) and the rule.
type Filter = (String, Vec<(u32, String)>);

/// The file name patterns of each MIME type, from shared-mime-info.
fn mime_globs() -> HashMap<String, Vec<String>> {
    let mut globs: HashMap<String, Vec<String>> = HashMap::new();
    for line in std::fs::read_to_string(MIME_GLOBS).unwrap_or_default().lines() {
        let fields: Vec<&str> = line.split(':').collect();
        if !line.starts_with('#') && fields.len() >= 3 {
            globs
                .entry(fields[1].to_string())
                .or_default()
                .push(fields[2].to_string());
        }
    }
    globs
}

/// A path option, which the portal sends as bytes ending in a zero.
fn path_option(options: &VariantDict, key: &str) -> String {
    let bytes = options.lookup::<Vec<u8>>(key).ok().flatten().unwrap_or_default();
    let end = bytes.iter().rposition(|b| *b != 0).map_or(0, |i| i + 1);
    String::from_utf8_lossy(&bytes[..end]).into_owned()
}

/// A filter's rules as file name patterns; a MIME type, such as image/png or
/// image/*, becomes the patterns of the types it names.
fn patterns(rules: &[(u32, String)], globs: &HashMap<String, Vec<String>>) -> Vec<String> {
    let mut found = BTreeSet::new();
    for (kind, rule) in rules {
        if *kind == 0 {
            found.insert(rule.clone());
        } else if let Some(prefix) = rule.strip_suffix('*').filter(|_| rule.ends_with("/*")) {
            found.extend(
                globs
                    .iter()
                    .filter(|(mime, _)| mime.starts_with(prefix))
                    .flat_map(|(_, g)| g.clone()),
            );
        } else {
            found.extend(globs.get(rule).cloned().unwrap_or_default());
        }
    }
    if found.is_empty() {
        vec!["*".to_string()]
    } else {
        found.into_iter().collect()
    }
}

/// What the shell needs to show the file chooser.
fn file_question(method: &str, title: &str, options: &VariantDict, filters: &[Variant]) -> Value {
    let unpacked: Vec<Filter> = filters.iter().filter_map(|f| f.get()).collect();
    let current = options.lookup_value("current_filter", None);
    let globs = if unpacked
        .iter()
        .any(|(_, rules)| rules.iter().any(|(kind, _)| *kind == 1))
    {
        mime_globs()
    } else {
        HashMap::new()
    };
    let mut folder = path_option(options, "current_folder");
    let mut name = request::text(options, "current_name");
    let current_file = path_option(options, "current_file");
    if !current_file.is_empty() {
        let path = std::path::Path::new(&current_file);
        folder = path
            .parent()
            .map(|p| p.to_string_lossy().into_owned())
            .unwrap_or_default();
        name = path
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
    }
    json!({
        "portal": "file-chooser",
        "save": method == "SaveFile",
        "title": title,
        "accept": request::text(options, "accept_label"),
        "multiple": request::flag(options, "multiple", false),
        "folders": request::flag(options, "directory", false),
        "filters": unpacked.iter().map(|(name, rules)| json!({"name": name, "patterns": patterns(rules, &globs)}))
            .collect::<Vec<_>>(),
        "filter": current.and_then(|c| filters.iter().position(|f| *f == c)).unwrap_or(0),
        "folder": folder,
        "name": name,
    })
}

/// The file chooser's answer: the files, and the filter picked.
fn file_results(answer: &Value, filters: &[Variant]) -> (u32, Results) {
    let paths: Vec<&str> = answer
        .get("paths")
        .and_then(Value::as_array)
        .map(|p| p.iter().filter_map(Value::as_str).collect())
        .unwrap_or_default();
    if paths.is_empty() {
        return (
            if answer.get("paths").is_some() {
                CANCELLED
            } else {
                ENDED
            },
            Results::new(),
        );
    }
    let uris: Vec<String> = paths.iter().map(|p| request::uri(p)).collect();
    let mut results = Results::from([("uris".to_string(), uris.to_variant())]);
    let chosen = answer.get("filter").and_then(Value::as_i64).unwrap_or(-1);
    if let Some(filter) = usize::try_from(chosen).ok().and_then(|i| filters.get(i)) {
        results.insert("current_filter".to_string(), filter.clone());
    }
    (CHOSEN, results)
}

pub fn file_chooser(
    connection: &gio::DBusConnection,
    method: &str,
    parameters: Variant,
    invocation: gio::DBusMethodInvocation,
) {
    let handle = request::arg(&parameters, 0);
    let title = request::arg(&parameters, 3);
    let options = request::options(&parameters, 4);
    let filters: Vec<Variant> = options
        .lookup_value("filters", None)
        .map(|f| f.iter().collect())
        .unwrap_or_default();
    let question = file_question(method, &title, &options, &filters);
    Request::new(connection, invocation, &handle).ask_shell(question, move |answer| file_results(answer, &filters));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_mime_type_is_its_patterns_and_a_filter_without_any_shows_everything() {
        let globs = HashMap::from([
            ("image/png".to_string(), vec!["*.png".to_string()]),
            (
                "image/jpeg".to_string(),
                vec!["*.jpg".to_string(), "*.jpeg".to_string()],
            ),
            ("text/plain".to_string(), vec!["*.txt".to_string()]),
        ]);
        let rules = [(1, "image/*".to_string()), (0, "*.webp".to_string())];
        assert_eq!(patterns(&rules, &globs), ["*.jpeg", "*.jpg", "*.png", "*.webp"]);
        assert_eq!(patterns(&[(1, "text/plain".to_string())], &globs), ["*.txt"]);
        assert_eq!(patterns(&[(1, "application/x-unknown".to_string())], &globs), ["*"]);
    }

    #[test]
    fn a_path_option_drops_its_trailing_zero() {
        let options = VariantDict::new(None);
        options.insert_value("current_folder", &b"/home/person\0".to_vec().to_variant());
        assert_eq!(path_option(&options, "current_folder"), "/home/person");
        assert_eq!(path_option(&options, "current_file"), "");
    }
}
