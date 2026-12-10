// Skills: instructions the model reads only when a request needs them, such
// as how to write a longer text, so the prompt every request sends stays
// short. The prompt lists each skill's name and description; the model reads
// one with the use_skill action (actions/reading.rs).
//
// A skill is a Markdown file with a header:
//
//     ---
//     name: writing
//     description: When to use it, as the model's list shows it.
//     temperature: 0.8
//     ---
//     The instructions.
//
// temperature, if given, is what the model answers with after reading the
// skill in that request; without it, the model's own (models.json).
//
// The OS's skills are in skills/ here, installed to
// /usr/share/shapebit/assistant/skills ($ASSISTANT_SKILLS in tests), and stay
// as they are; the person's own are in $XDG_CONFIG_HOME/assistant/skills,
// NAME.md, which Settings > Assistant adds, changes, and deletes (save,
// delete). A skill of the person's with the name of one of the OS's is left
// out.

use std::path::{Path, PathBuf};

use serde_json::{Value, json};

use crate::system::{config, env, fill};
use crate::translations::tr;

#[derive(Clone, Debug, PartialEq)]
pub struct Skill {
    pub name: String,
    pub description: String,
    pub temperature: Option<f64>,
    pub instructions: String,
    pub own: bool,
    pub path: PathBuf,
}

impl Skill {
    /// What the shell shows of it.
    pub fn describe(&self) -> Value {
        json!({"name": self.name, "description": self.description, "temperature": self.temperature,
               "instructions": self.instructions, "own": self.own})
    }
}

fn vendor() -> PathBuf {
    env("ASSISTANT_SKILLS")
        .map(PathBuf::from)
        .filter(|p| p.is_dir())
        .unwrap_or_else(|| PathBuf::from("/usr/share/shapebit/assistant/skills"))
}

fn own_dir() -> PathBuf {
    config().join("assistant").join("skills")
}

/// Whether a name is up to 40 small letters, digits, and dashes, not
/// beginning with a dash.
fn good_name(name: &str) -> bool {
    let fits = |c: char| c.is_ascii_lowercase() || c.is_ascii_digit();
    name.chars().next().is_some_and(fits) && name.len() <= 40 && name.chars().all(|c| fits(c) || c == '-')
}

/// A skill, or None when its header is missing or wrong.
pub fn parse(text: &str) -> Option<Skill> {
    let text = text.replace("\r\n", "\n");
    let rest = text.strip_prefix("---\n")?;
    let end = rest
        .find("\n---\n")
        .or_else(|| rest.starts_with("---\n").then_some(usize::MAX))?;
    // An empty header: "---\n---\n" has none of its own.
    let (header, body) = if end == usize::MAX {
        ("", &rest[4..])
    } else {
        (&rest[..end], &rest[end + 5..])
    };
    let mut fields = Vec::new();
    for line in header.lines() {
        let (key, value) = line.split_once(':').unwrap_or((line, ""));
        fields.push((key.trim().to_string(), value.trim().to_string()));
    }
    let field = |name: &str| fields.iter().rev().find(|(k, _)| k == name).map(|(_, v)| v.clone());
    let mut skill = Skill {
        name: field("name").unwrap_or_default(),
        description: field("description").unwrap_or_default(),
        temperature: None,
        instructions: body.trim().to_string(),
        own: false,
        path: PathBuf::new(),
    };
    if !good_name(&skill.name) || skill.description.is_empty() || skill.instructions.is_empty() {
        return None;
    }
    if let Some(temperature) = field("temperature") {
        let temperature: f64 = temperature.parse().ok()?;
        if !(0.0..=2.0).contains(&temperature) {
            return None;
        }
        skill.temperature = Some(temperature);
    }
    Some(skill)
}

fn read_dir(directory: &Path) -> Vec<PathBuf> {
    let mut found: Vec<PathBuf> = std::fs::read_dir(directory)
        .map(|entries| {
            entries
                .flatten()
                .map(|e| e.path())
                .filter(|p| p.extension().is_some_and(|e| e == "md"))
                .collect()
        })
        .unwrap_or_default();
    found.sort();
    found
}

/// The skills: the OS's, then the person's.
pub fn load() -> Vec<Skill> {
    let mut found: Vec<Skill> = Vec::new();
    for (own, directory) in [(false, vendor()), (true, own_dir())] {
        for path in read_dir(&directory) {
            let Some(mut skill) = std::fs::read_to_string(&path).ok().and_then(|text| parse(&text)) else {
                continue;
            };
            if found.iter().any(|s| s.name == skill.name) {
                continue;
            }
            skill.own = own;
            skill.path = path;
            found.push(skill);
        }
    }
    found
}

pub fn find(name: &str) -> Option<Skill> {
    load().into_iter().find(|s| s.name == name)
}

fn render(name: &str, description: &str, temperature: Option<&str>, instructions: &str) -> String {
    let mut header = vec![format!("name: {name}"), format!("description: {description}")];
    if let Some(temperature) = temperature {
        header.push(format!("temperature: {temperature}"));
    }
    format!("---\n{}\n---\n{}\n", header.join("\n"), instructions.trim())
}

/// Adds or changes one of the person's skills; `previous`, its name before,
/// when changing one. The error is for people.
pub fn save(
    name: &str,
    description: &str,
    temperature: Option<&Value>,
    instructions: &str,
    previous: Option<&str>,
) -> Result<Skill, String> {
    let name = name.trim().to_lowercase();
    let description = description.split_whitespace().collect::<Vec<_>>().join(" ");
    let found = load();
    let existing = found.iter().find(|s| s.name == name);
    if !good_name(&name) {
        return Err(tr(
            "A name is up to 40 small letters, digits, and dashes, such as meeting-notes.",
        ));
    }
    if existing.is_some_and(|s| !s.own) {
        return Err(fill(
            &tr("{name} is a skill of the system's; choose another name."),
            &[("name", &name)],
        ));
    }
    if existing.is_some() && Some(name.as_str()) != previous {
        return Err(fill(&tr("You have a skill called {name} already."), &[("name", &name)]));
    }
    let temperature = match temperature {
        None | Some(Value::Null) => None,
        Some(Value::Number(number)) => Some(number.to_string()),
        Some(_) => return Err(tr("The temperature is a number.")),
    };
    let text = render(&name, &description, temperature.as_deref(), instructions);
    let Some(mut skill) = parse(&text) else {
        return Err(tr(
            "A skill needs a description, instructions, and a temperature from 0 to 2, if any.",
        ));
    };
    let directory = own_dir();
    let write = || -> std::io::Result<PathBuf> {
        std::fs::create_dir_all(&directory)?;
        let partial = directory.join(format!(".{name}.partial"));
        std::fs::write(&partial, &text)?;
        let path = directory.join(format!("{name}.md"));
        std::fs::rename(partial, &path)?;
        Ok(path)
    };
    let path = write().map_err(|error| error.to_string())?;
    // A renamed skill, or one whose file had another name, leaves no copy.
    if let Some(old) = previous.and_then(|p| found.iter().find(|s| s.name == p)) {
        if old.own && old.path != path {
            let _ = std::fs::remove_file(&old.path);
        }
    }
    skill.own = true;
    skill.path = path;
    Ok(skill)
}

pub fn delete(name: &str) -> Result<(), String> {
    match find(name) {
        Some(skill) if skill.own => {
            let _ = std::fs::remove_file(skill.path);
            Ok(())
        }
        _ => Err(fill(&tr("You have no skill called {name}."), &[("name", name)])),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::system::tests::Environment;

    fn skill(directory: &Path, name: &str, body: &str) {
        std::fs::create_dir_all(directory).unwrap();
        std::fs::write(directory.join(format!("{name}.md")), body).unwrap();
    }

    /// The OS's skills, with writing, and the person's folder.
    fn folders(environment: &Environment) -> PathBuf {
        let vendor = environment.folder.join("vendor");
        skill(
            &vendor,
            "writing",
            "---\nname: writing\ndescription: Write.\ntemperature: 0.8\n---\nWrite well.\n",
        );
        environment.set("ASSISTANT_SKILLS", &vendor);
        environment.set("XDG_CONFIG_HOME", &environment.folder.join("config"));
        environment.folder.join("config/assistant/skills")
    }

    #[test]
    fn skills_are_read_and_the_oses_stay_as_they_are() {
        let environment = Environment::new();
        let own = folders(&environment);
        skill(&own, "mine", "---\nname: writing\ndescription: My way.\n---\nShort.\n");
        skill(&own, "plain", "---\nname: plain\ndescription: Plain.\n---\nBe plain.\n");
        let writing = find("writing").unwrap();
        assert_eq!(
            writing.describe(),
            json!({"name": "writing", "description": "Write.", "temperature": 0.8, "instructions": "Write well.", "own": false})
        );
        let plain = find("plain").unwrap();
        assert!(plain.instructions == "Be plain." && plain.own);
    }

    #[test]
    fn a_persons_skill_is_added_changed_renamed_and_deleted() {
        let environment = Environment::new();
        let own = folders(&environment);
        save(
            "Notes",
            " Sum up\n notes. ",
            Some(&json!(0.5)),
            "List the decisions.",
            None,
        )
        .unwrap();
        assert_eq!(
            std::fs::read_to_string(own.join("notes.md")).unwrap(),
            "---\nname: notes\ndescription: Sum up notes.\ntemperature: 0.5\n---\nList the decisions.\n"
        );
        save("notes", "Sum up notes.", None, "List the tasks.", Some("notes")).unwrap();
        let notes = find("notes").unwrap();
        assert!(notes.instructions == "List the tasks." && notes.temperature.is_none());
        save("meeting-notes", "Sum up notes.", None, "List the tasks.", Some("notes")).unwrap();
        let names: Vec<_> = std::fs::read_dir(&own)
            .unwrap()
            .flatten()
            .map(|e| e.file_name())
            .collect();
        assert_eq!(names, ["meeting-notes.md"]);
        delete("meeting-notes").unwrap();
        assert_eq!(std::fs::read_dir(&own).unwrap().count(), 0);
    }

    #[test]
    fn a_skill_that_cant_be_saved_says_why() {
        let environment = Environment::new();
        folders(&environment);
        let cases = [
            ("writing", "x", json!(null), "skill of the system's"),
            ("Bad name", "x", json!(null), "small letters"),
            ("a", "", json!(null), "needs a description"),
            ("a", "x", json!(3), "from 0 to 2"),
            ("a", "x", json!("hot"), "is a number"),
        ];
        for (name, description, temperature, why) in cases {
            let error = save(name, description, Some(&temperature), "x", None).unwrap_err();
            assert!(error.contains(why), "{error}");
        }
        save("a", "x", None, "x", None).unwrap();
        assert!(save("a", "y", None, "y", None).unwrap_err().contains("already"));
        assert!(delete("writing").unwrap_err().contains("no skill called writing"));
    }

    #[test]
    fn a_skill_with_a_wrong_header_is_left_out() {
        for wrong in [
            "no header",
            "---\nname: Bad Name\ndescription: x\n---\nx",
            "---\nname: a\n---\nno description",
            "---\nname: a\ndescription: x\ntemperature: hot\n---\nx",
            "---\nname: a\ndescription: x\ntemperature: 3\n---\nx",
            "---\nname: a\ndescription: x\n---\n",
        ] {
            assert!(parse(wrong).is_none(), "{wrong}");
        }
    }

    #[test]
    fn the_oses_skills_are_well_formed() {
        let folder = Path::new(env!("CARGO_MANIFEST_DIR")).join("skills");
        let shipped = read_dir(&folder);
        assert!(!shipped.is_empty());
        for path in shipped {
            let skill = parse(&std::fs::read_to_string(&path).unwrap()).expect("a skill");
            assert_eq!(skill.name, path.file_stem().unwrap().to_str().unwrap());
        }
    }
}
