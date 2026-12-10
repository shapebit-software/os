// Actions that read: the computer's status, the person's files, skills,
// and what web pages say.

use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};

use super::settings::{bluetooth_on, brightness, volume, wifi_on};
use super::{Context, Done, Failed, Plan, on_off, run, text};
use crate::system::{env, fill, home};
use crate::translations::tr;
use crate::{skills, web};

fn battery() -> String {
    let sysfs = PathBuf::from(env("ASSISTANT_SYSFS").unwrap_or_else(|| "/sys".into()));
    let mut supplies: Vec<PathBuf> = std::fs::read_dir(sysfs.join("class/power_supply"))
        .map(|entries| entries.flatten().map(|e| e.path()).collect())
        .unwrap_or_default();
    supplies.sort();
    let read = |path: PathBuf| std::fs::read_to_string(path).map(|t| t.trim().to_string());
    for supply in supplies {
        if read(supply.join("type")).is_ok_and(|t| t == "Battery") {
            if let (Ok(capacity), Ok(status)) = (read(supply.join("capacity")), read(supply.join("status"))) {
                return format!("{capacity}%, {}", status.to_lowercase());
            }
        }
    }
    "none".into()
}

fn free_space(path: &Path) -> Result<f64, Failed> {
    let path = std::ffi::CString::new(path.as_os_str().as_encoded_bytes()).map_err(|e| e.to_string())?;
    let mut stat: libc::statvfs = unsafe { std::mem::zeroed() };
    // SAFETY: a path that ends with NUL, and a statvfs to fill.
    if unsafe { libc::statvfs(path.as_ptr(), &mut stat) } != 0 {
        return Err(std::io::Error::last_os_error().to_string());
    }
    Ok(stat.f_bavail as f64 * stat.f_frsize as f64)
}

pub(super) fn get_status(context: &Context, _: &Map<String, Value>) -> Result<Plan, Failed> {
    let context = context.clone();
    Ok(Plan::new(tr("Check the computer's status"), move || {
        let time = run(&["env", "LC_ALL=C", "date", "+%A %d %B %Y, %H:%M %Z"], 20).unwrap_or_default();
        let mut facts = vec![("time", Ok(time.trim().to_string()))];
        facts.push(("battery", Ok(battery())));
        facts.push((
            "network",
            (|| {
                let said = run(&["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"], 20)?;
                let connected: Vec<String> = said
                    .lines()
                    .filter_map(|line| {
                        let mut parts = line.splitn(3, ':');
                        let (kind, state, name) = (parts.next()?, parts.next()?, parts.next()?);
                        (state == "connected").then(|| format!("{kind} {name}"))
                    })
                    .collect();
                Ok(if connected.is_empty() {
                    "not connected".into()
                } else {
                    connected.join(", ")
                })
            })(),
        ));
        facts.push(("wifi", wifi_on().map(|on| on_off(on).into())));
        facts.push(("bluetooth", bluetooth_on().map(|on| on_off(on).into())));
        facts.push((
            "volume",
            volume().map(|(level, muted)| format!("{level}%{}", if muted { ", muted" } else { "" })),
        ));
        facts.push(("brightness", brightness().map(|b| format!("{b}%"))));
        facts.push(("keyboard layout", context.shell("keyboardLayout", &[])));
        facts.push((
            "free disk space",
            free_space(&home()).map(|free| format!("{:.1} GB", free / 1e9)),
        ));
        let said: Vec<String> = facts
            .into_iter()
            .map(|(name, fact): (&str, Result<String, Failed>)| {
                format!("{name}: {}", fact.unwrap_or_else(|_| "unknown".into()))
            })
            .collect();
        Ok(Done::said(said.join("; ")))
    }))
}

/// Files under `folder`, not hidden, whose names hold `wanted`, depth first,
/// until there are enough or the time is up.
fn search(folder: &Path, home: &Path, wanted: &str, found: &mut Vec<String>, deadline: Instant) {
    let Ok(entries) = std::fs::read_dir(folder) else { return };
    let mut folders = Vec::new();
    for entry in entries.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        if entry.file_type().is_ok_and(|t| t.is_dir()) {
            if !name.starts_with('.') {
                folders.push(entry.path());
            }
        } else if name.to_lowercase().contains(wanted) {
            found.push(
                entry
                    .path()
                    .strip_prefix(home)
                    .unwrap_or(&entry.path())
                    .to_string_lossy()
                    .into_owned(),
            );
        }
    }
    for folder in folders {
        if found.len() >= 20 || Instant::now() > deadline {
            return;
        }
        search(&folder, home, wanted, found, deadline);
    }
}

pub(super) fn search_files(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let query = text(arguments, "query");
    let title = fill(&tr("Search files for “{query}”"), &[("query", &query)]);
    Ok(Plan::new(title, move || {
        let home = home();
        let mut found = Vec::new();
        search(
            &home,
            &home,
            &query.to_lowercase(),
            &mut found,
            Instant::now() + Duration::from_secs(5),
        );
        found.truncate(20);
        Ok(Done::said(if found.is_empty() {
            format!("No file named like {query}.")
        } else {
            format!("Found in the home folder: {}", found.join("; "))
        }))
    }))
}

pub(super) fn use_skill(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let name = text(arguments, "name");
    let found = skills::load();
    let Some(skill) = found.iter().find(|s| s.name == name.trim().to_lowercase()).cloned() else {
        let names: Vec<&str> = found.iter().map(|s| s.name.as_str()).collect();
        let listed = if names.is_empty() { tr("none") } else { names.join(", ") };
        return Err(fill(
            &tr("No skill is called {name}. Skills: {skills}."),
            &[("name", &name), ("skills", &listed)],
        ));
    };
    let title = fill(&tr("Use the {name} skill"), &[("name", &skill.name)]);
    let mut plan = Plan::new(title, move || Ok(Done::said(skill.instructions)));
    if let Some(temperature) = found
        .iter()
        .find(|s| s.name == name.trim().to_lowercase())
        .and_then(|s| s.temperature)
    {
        plan.options.insert("temperature".into(), json!(temperature));
    }
    Ok(plan)
}

// The web: what pages say, as text (web.rs).

pub(super) fn site(address: &str) -> String {
    crate::http::Url::parse(address).map_or_else(|| address.to_string(), |url| url.host)
}

/// The address, with https:// if none was given. Nothing is looked up
/// before the person allows it: even the name's lookup tells the site.
pub(super) fn web_address(url: &str) -> Result<String, Failed> {
    let address = if url.contains("://") {
        url.trim().to_string()
    } else {
        format!("https://{}", url.trim())
    };
    match crate::http::Url::parse(&address) {
        Some(_) => Ok(address),
        None => Err(tr("Only web addresses, http or https, can be used.")),
    }
}

pub(super) fn read_web_page(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let address = web_address(&text(arguments, "url"))?;
    let title = fill(&tr("Read {site}"), &[("site", &site(&address))]);
    let reading = address.clone();
    Ok(Plan::new(title, move || web::read_page(&reading).map(Done::said)).detail(address))
}

pub(super) fn search_wikipedia(_: &Context, arguments: &Map<String, Value>) -> Result<Plan, Failed> {
    let query = text(arguments, "query");
    let title = fill(&tr("Search Wikipedia for “{query}”"), &[("query", &query)]);
    Ok(Plan::new(title, move || web::search_wikipedia(&query).map(Done::said)))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_web_address_is_https_unless_it_says() {
        assert_eq!(web_address(" example.org/news ").unwrap(), "https://example.org/news");
        assert!(web_address("ftp://example.org").is_err());
        assert_eq!(site("https://Example.org/news"), "example.org");
    }
}
