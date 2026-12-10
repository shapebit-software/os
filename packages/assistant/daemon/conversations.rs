// Conversations the person keeps: listed, searched, deleted, and restored
// for a while after; and ephemeral ones, forgotten.

use serde_json::{Value, json};

use crate::assistant::{Assistant, State, data, string, text};
use crate::system::{first, read_json};

// How long a deleted conversation can be restored, in seconds.
const RESTORE: f64 = 60.0;

impl Assistant {
    pub(crate) fn summaries(&self, s: &State) -> Vec<Value> {
        let mut listed: Vec<Value> = s
            .conversations
            .values()
            .filter(|c| c.get("ephemeral") != Some(&json!(true)))
            .map(|c| {
                let said: Vec<&Value> = c["messages"]
                    .as_array()
                    .into_iter()
                    .flatten()
                    .filter(|m| matches!(text(m, "role"), "user" | "assistant") && !text(m, "text").is_empty())
                    .collect();
                let snippet = said.last().map_or(String::new(), |m| first(text(m, "text"), 120));
                json!({"id": c["id"], "title": c["title"], "updated": c["updated"], "snippet": snippet})
            })
            .collect();
        listed.sort_by(|a, b| {
            let updated = |v: &Value| v["updated"].as_f64().unwrap_or(0.0);
            updated(b).partial_cmp(&updated(a)).unwrap_or(std::cmp::Ordering::Equal)
        });
        listed
    }

    /// An ephemeral conversation, gone with what it waited on; the activity
    /// log keeps what was done.
    pub(crate) fn forget(&self, s: &mut State, id: &str) {
        if s.conversations
            .get(id)
            .is_none_or(|c| c.get("ephemeral") != Some(&json!(true)))
        {
            return;
        }
        s.conversations.shift_remove(id);
        s.queue.retain(|(c, _)| c != id);
        if s.current.as_ref().is_some_and(|(c, _)| c == id) {
            self.stop(s);
        }
        self.tell_status(s);
    }

    pub(crate) fn delete(&self, s: &mut State, id: &str) {
        let Some(conversation) = s.conversations.shift_remove(id) else {
            return;
        };
        s.queue.retain(|(c, _)| c != id);
        if s.current.as_ref().is_some_and(|(c, _)| c == id) {
            self.stop(s);
        }
        purge();
        let deleted = data().join("deleted");
        let _ = std::fs::create_dir_all(&deleted);
        let path = data().join("conversations").join(format!("{id}.json"));
        if path.exists() {
            let moved = deleted.join(format!("{id}.json"));
            if std::fs::rename(&path, &moved).is_ok() {
                if let Ok(file) = std::fs::File::options().write(true).open(&moved) {
                    let _ = file.set_modified(std::time::SystemTime::now());
                }
            }
        }
        self.emit(s, "deleted", json!({"id": id, "title": conversation["title"]}));
        self.tell_conversations(s);
        self.tell_status(s);
    }

    pub(crate) fn restore(&self, s: &mut State, id: &str) {
        let path = data().join("deleted").join(format!("{id}.json"));
        let Some(mut conversation) = read_json(&path).filter(|c| text(c, "id") == id && !id.is_empty()) else {
            return;
        };
        settle(&mut conversation);
        self.save(&conversation);
        s.conversations.insert(id.to_string(), conversation);
        let _ = std::fs::remove_file(path);
        self.tell_conversations(s);
    }

    pub(crate) fn search(&self, s: &State, query: &str) -> Vec<Value> {
        let wanted = query.trim().to_lowercase();
        self.summaries(s)
            .into_iter()
            .filter(|summary| {
                wanted.is_empty()
                    || text(summary, "title").to_lowercase().contains(&wanted)
                    || s.conversations[text(summary, "id")]["messages"]
                        .as_array()
                        .into_iter()
                        .flatten()
                        .any(|m| string(m.get("text")).to_lowercase().contains(&wanted))
            })
            .map(|summary| summary["id"].clone())
            .collect()
    }
}

/// What a stop of the service ended: nothing is left under way.
pub(crate) fn settle(conversation: &mut Value) {
    for message in conversation["messages"].as_array_mut().into_iter().flatten() {
        match text(message, "state") {
            "queued" | "thinking" | "starting" | "answering" => message["state"] = json!("stopped"),
            "proposed" | "running" => message["state"] = json!("cancelled"),
            _ => {}
        }
        if let Some(fields) = message.as_object_mut() {
            fields.remove("undoable");
            fields.remove("images");
        }
    }
}

/// Deleted conversations past the time to restore them.
pub(crate) fn purge() {
    let Ok(entries) = std::fs::read_dir(data().join("deleted")) else {
        return;
    };
    for entry in entries.flatten() {
        let old = entry
            .metadata()
            .and_then(|m| m.modified())
            .ok()
            .and_then(|m| m.elapsed().ok())
            .is_some_and(|age| age.as_secs_f64() > RESTORE);
        if old && entry.path().extension().is_some_and(|e| e == "json") {
            let _ = std::fs::remove_file(entry.path());
        }
    }
}
