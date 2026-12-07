// The assistant's state, and what the shell asks of it (main.rs tells the
// protocol). One lock holds it all, as one request is worked on at a time
// (work.rs); what is said to the shell goes out under it, in order.

use std::collections::{HashMap, VecDeque};
use std::io::Write;
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};

use crate::actions::{self, Context, GROUPS, Undo};
use crate::chatgpt::{self, SignIn};
use crate::http::Stopper;
use crate::models;
use crate::prompt::{self, title_of, told_context};
use crate::providers;
use crate::skills;
use crate::system::{self, first, home, new_id, now, read_json, write_json};
use crate::translations::tr;

// How long a deleted conversation can be restored, in seconds.
const RESTORE: f64 = 60.0;

fn folder(variable: &str, fallback: &str) -> PathBuf {
    system::env(variable)
        .map(PathBuf::from)
        .unwrap_or_else(|| home().join(fallback))
        .join("assistant")
}

pub fn data() -> PathBuf {
    folder("XDG_DATA_HOME", ".local/share")
}

fn config() -> PathBuf {
    folder("XDG_CONFIG_HOME", ".config")
}

fn state() -> PathBuf {
    folder("XDG_STATE_HOME", ".local/state")
}

/// What a local model last read before the conversation: the model, the
/// system prompt, and the tools.
pub type Before = (String, String, Value);

pub struct State {
    clients: Vec<(u64, UnixStream)>,
    pub context: Context,
    pub conversations: Map<String, Value>,
    /// The requests waiting: (conversation id, user message id).
    pub queue: VecDeque<(String, String)>,
    /// The request under way: its conversation, and what stops its chat.
    pub current: Option<(String, Option<Arc<Stopper>>)>,
    pub stopping: bool,
    /// What a local model last read before the conversation, and when.
    pub primed: Option<(Before, Instant)>,
    pub locked: bool,
    pub status: String,
    /// The request under way: whether it carries text from elsewhere, and
    /// the options its skills set for the model.
    pub tainted: bool,
    pub options: Map<String, Value>,
    /// Whether the model read pictures when last looked at, by model id.
    seen: HashMap<String, bool>,
    /// The ChatGPT account signed in, {email}, and a sign-in under way.
    account: Option<Value>,
    signin: Option<SignIn>,
    /// How to undo what each card did.
    pub undo: HashMap<String, Undo>,
    /// The last message of the request under way: its replies and cards go
    /// after it, before what was sent since.
    pub tail: Option<String>,
    pub settings: Map<String, Value>,
}

pub struct Assistant {
    pub state: Mutex<State>,
    pub changed: Condvar,
}

/// A JSON value as Python's str() writes it, for what the shell sends.
fn string(value: Option<&Value>) -> String {
    match value {
        None => String::new(),
        Some(Value::String(text)) => text.clone(),
        Some(Value::Null) => "None".into(),
        Some(other) => other.to_string(),
    }
}

fn event(name: &str, fields: Value) -> Value {
    let mut said = Map::new();
    said.insert("event".into(), json!(name));
    if let Value::Object(fields) = fields {
        said.extend(fields);
    }
    Value::Object(said)
}

pub fn text<'a>(value: &'a Value, key: &str) -> &'a str {
    value.get(key).and_then(Value::as_str).unwrap_or("")
}

impl Assistant {
    pub fn new() -> Arc<Assistant> {
        let mut settings = json!({"model": "", "grants": [], "retention": 30, "loading": "ready"})
            .as_object()
            .unwrap()
            .clone();
        if let Some(Value::Object(kept)) = read_json(&config().join("settings.json")) {
            settings.extend(kept);
        }
        let mut state = State {
            clients: Vec::new(),
            context: Context::new(),
            conversations: Map::new(),
            queue: VecDeque::new(),
            current: None,
            stopping: false,
            primed: None,
            locked: false,
            status: "idle".into(),
            tainted: false,
            options: Map::new(),
            seen: HashMap::new(),
            account: chatgpt::account(),
            signin: None,
            undo: HashMap::new(),
            tail: None,
            settings,
        };
        let folder = data().join("conversations");
        let _ = std::fs::create_dir_all(&folder);
        let mut paths: Vec<PathBuf> = std::fs::read_dir(&folder)
            .map(|e| {
                e.flatten()
                    .map(|e| e.path())
                    .filter(|p| p.extension().is_some_and(|x| x == "json"))
                    .collect()
            })
            .unwrap_or_default();
        paths.sort();
        for path in paths {
            let stem = path.file_stem().unwrap_or_default().to_string_lossy().into_owned();
            if let Some(mut conversation) = read_json(&path).filter(|c| text(c, "id") == stem) {
                settle(&mut conversation);
                state.conversations.insert(stem, conversation);
            }
        }
        let assistant = Arc::new(Assistant {
            state: Mutex::new(state),
            changed: Condvar::new(),
        });
        {
            let mut s = assistant.lock();
            purge();
            prune_activity(&s);
            assistant.vision_changed(&mut s);
        }
        assistant
    }

    pub fn lock(&self) -> MutexGuard<'_, State> {
        self.state.lock().unwrap_or_else(|e| e.into_inner())
    }

    pub fn wait<'a>(&self, guard: MutexGuard<'a, State>) -> MutexGuard<'a, State> {
        self.changed.wait(guard).unwrap_or_else(|e| e.into_inner())
    }

    // The shell's connections.

    pub fn join(&self, s: &mut State, id: u64, stream: UnixStream) {
        s.clients.push((id, stream));
    }

    pub fn leave(&self, s: &mut State, id: u64) {
        s.clients.retain(|(client, _)| *client != id);
    }

    /// Writes a line to one connection; false if it is gone.
    pub fn write(s: &mut State, id: u64, value: &Value) -> bool {
        let line = format!("{value}\n");
        let gone = match s.clients.iter_mut().find(|(client, _)| *client == id) {
            Some((_, stream)) => stream.write_all(line.as_bytes()).is_err(),
            None => true,
        };
        if gone {
            s.clients.retain(|(client, _)| *client != id);
        }
        !gone
    }

    pub fn emit(&self, s: &mut State, name: &str, fields: Value) {
        let line = format!("{}\n", event(name, fields));
        s.clients
            .retain_mut(|(_, stream)| match stream.write_all(line.as_bytes()) {
                Ok(()) => true,
                Err(_) => {
                    let _ = stream.shutdown(std::net::Shutdown::Both);
                    false
                }
            });
    }

    // Keeping.

    pub fn save(&self, conversation: &Value) {
        if conversation.get("ephemeral") == Some(&json!(true)) {
            return;
        }
        let path = data()
            .join("conversations")
            .join(format!("{}.json", text(conversation, "id")));
        let _ = write_json(&path, conversation, false);
    }

    /// The conversation, if it is there, saved.
    pub fn save_id(&self, s: &State, id: &str) {
        if let Some(conversation) = s.conversations.get(id) {
            self.save(conversation);
        }
    }

    fn save_settings(&self, s: &State) {
        let _ = write_json(
            &config().join("settings.json"),
            &Value::Object(s.settings.clone()),
            false,
        );
    }

    pub fn log(&self, kind: &str, fields: Value) {
        let mut line = json!({"time": now(), "kind": kind});
        if let (Some(line), Value::Object(fields)) = (line.as_object_mut(), fields) {
            line.extend(fields);
        }
        let folder = state();
        let _ = std::fs::create_dir_all(&folder);
        let file = std::fs::OpenOptions::new()
            .create(true)
            .append(true)
            .open(folder.join("activity.jsonl"));
        if let Ok(mut file) = file {
            let _ = writeln!(file, "{line}");
        }
    }

    // Telling the shell.

    fn summaries(&self, s: &State) -> Vec<Value> {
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

    pub fn tell_conversations(&self, s: &mut State) {
        let listed = self.summaries(s);
        self.emit(s, "conversations", json!({"conversations": listed}));
    }

    pub fn model_entry(&self, s: &State) -> Option<Value> {
        let entries = models::catalog();
        let chosen = s.settings.get("model").and_then(Value::as_str).unwrap_or("");
        entries
            .iter()
            .find(|e| models::text(e, "id") == chosen && !chosen.is_empty())
            .or_else(|| entries.iter().find(|e| models::ready(e)))
            .or(entries.first())
            .cloned()
    }

    /// Whether the local model's vision projector came or went since last
    /// looked at: its server, if running, starts again to load it or not.
    fn vision_changed(&self, s: &mut State) -> bool {
        let Some(entry) = self.model_entry(s).filter(models::local) else {
            return false;
        };
        let sees = models::sees(&entry);
        let id = models::text(&entry, "id").to_string();
        let changed = *s.seen.get(&id).unwrap_or(&sees) != sees;
        s.seen.insert(id, sees);
        if changed {
            let unit = format!("llama-server@{}.service", models::text(&entry, "extra"));
            system::quietly(&["systemctl", "--user", "try-restart", &unit], Duration::from_secs(30));
        }
        changed
    }

    pub fn status_fields(&self, s: &State) -> Value {
        let entry = self.model_entry(s);
        let attention = s
            .conversations
            .values()
            .flat_map(|c| c["messages"].as_array().into_iter().flatten())
            .any(|m| text(m, "state") == "proposed");
        json!({"status": s.status, "busy": s.current.is_some(), "queued": s.queue.len(), "attention": attention,
               "model": entry.as_ref().map(models::describe),
               "conversation": s.current.as_ref().map(|(id, _)| id)})
    }

    pub fn tell_status(&self, s: &mut State) {
        let fields = self.status_fields(s);
        self.emit(s, "status", fields);
    }

    fn settings_fields(&self, s: &State) -> Value {
        let groups: Map<String, Value> = actions::groups()
            .into_iter()
            .map(|(g, words)| (g.to_string(), json!(words)))
            .collect();
        let tools: Vec<Value> = actions::ACTIONS
            .iter()
            .map(|a| json!({"name": a.name, "description": a.description, "risk": a.risk, "group": a.group}))
            .collect();
        json!({"models": models::catalog().iter().map(models::describe).collect::<Vec<_>>(),
               "grants": s.settings["grants"], "groups": groups, "retention": s.settings["retention"],
               "loading": s.settings["loading"],
               "skills": skills::load().iter().map(skills::Skill::describe).collect::<Vec<_>>(),
               "providers": providers::describe(), "chatgpt": s.account, "tools": tools})
    }

    fn tell_settings(&self, s: &mut State) {
        let fields = self.settings_fields(s);
        self.emit(s, "settings", fields);
    }

    pub fn tell_message(&self, s: &mut State, conversation: &str, message: &str) {
        let found = message_in(s, conversation, message).cloned();
        if let Some(message) = found {
            self.emit(s, "message", json!({"conversation": conversation, "message": message}));
        }
    }

    fn grants(s: &State) -> Vec<String> {
        s.settings["grants"]
            .as_array()
            .into_iter()
            .flatten()
            .filter_map(Value::as_str)
            .map(str::to_string)
            .collect()
    }

    pub fn granted(s: &State, group: &str) -> bool {
        Self::grants(s).iter().any(|g| g == group)
    }

    fn grant(&self, s: &mut State, group: &str) {
        if let Some(grants) = s.settings.get_mut("grants").and_then(Value::as_array_mut) {
            grants.push(json!(group));
        }
        self.save_settings(s);
        self.log("grant", json!({"group": group}));
        self.tell_settings(s);
    }

    /// In a new thread, as what it does takes time.
    fn later(self: &Arc<Self>, work: impl FnOnce(&Arc<Assistant>) + Send + 'static) {
        let me = self.clone();
        std::thread::spawn(move || work(&me));
    }

    // What the shell asks.

    pub fn handle(self: &Arc<Self>, request: &Map<String, Value>) -> Option<Value> {
        let op = request.get("op").and_then(Value::as_str).unwrap_or("");
        let field = |name: &str| request.get(name);
        let mut s = self.lock();
        let s = &mut *s;
        match op {
            "hello" => {
                if let Some(pid) = field("pid").filter(|p| !p.is_null() && *p != &json!(0) && *p != "") {
                    s.context.shell_pid = Some(string(Some(pid)));
                }
                let mut said = event("state", json!({"conversations": self.summaries(s)}));
                for fields in [self.status_fields(s), self.settings_fields(s)] {
                    said.as_object_mut()
                        .unwrap()
                        .extend(fields.as_object().unwrap().clone());
                }
                return Some(said);
            }
            "open" => {
                let id = string(field("id"));
                return Some(match s.conversations.get(&id) {
                    Some(conversation) => event("conversation", conversation.clone()),
                    None => event("error", json!({"text": tr("No such conversation.")})),
                });
            }
            "send" => return self.send(s, request),
            "stop" => self.stop(s),
            "answer" => {
                let spoken = field("spoken") == Some(&json!(true));
                self.answer(s, &string(field("card")), &string(field("choice")), spoken);
            }
            "undo" => self.run_undo(s, &string(field("card"))),
            "rename" => {
                let id = string(field("id"));
                let title = string(field("title")).trim().to_string();
                if let Some(conversation) = s.conversations.get_mut(&id).filter(|_| !title.is_empty()) {
                    conversation["title"] = json!(first(&title, 80));
                    let conversation = conversation.clone();
                    self.save(&conversation);
                    self.tell_conversations(s);
                }
            }
            "delete" => self.delete(s, &string(field("id"))),
            "begin-voice" => {
                let id = new_id();
                let conversation = json!({"id": id, "title": tr("Voice"), "created": now(), "updated": now(),
                                          "messages": [], "ephemeral": true});
                s.conversations.insert(id.clone(), conversation);
                return Some(event("voice", json!({"conversation": id})));
            }
            "forget" => self.forget(s, &string(field("id"))),
            "tidy" => {
                let id = field("id").cloned().unwrap_or(Value::Null);
                let said = string(field("text"));
                self.later(move |me| me.tidy(id, &said));
            }
            "restore" => self.restore(s, &string(field("id"))),
            "search" => {
                let ids = self.search(s, &string(field("query")));
                return Some(event(
                    "results",
                    json!({"query": field("query").cloned().unwrap_or(json!("")), "ids": ids}),
                ));
            }
            "model" => {
                let id = string(field("id"));
                if models::catalog().iter().any(|e| models::text(e, "id") == id) {
                    s.settings.insert("model".into(), json!(id));
                    self.save_settings(s);
                    self.tell_status(s);
                    self.later(|me| me.apply_loading());
                }
            }
            "grant" => {
                let group = string(field("group"));
                if GROUPS.contains(&group.as_str()) && !Self::granted(s, &group) {
                    self.grant(s, &group);
                }
            }
            "revoke" => {
                let group = string(field("group"));
                if Self::granted(s, &group) {
                    if let Some(grants) = s.settings.get_mut("grants").and_then(Value::as_array_mut) {
                        if let Some(at) = grants.iter().position(|g| *g == json!(group)) {
                            grants.remove(at);
                        }
                    }
                    self.save_settings(s);
                    self.log("revoke", json!({"group": group}));
                    self.tell_settings(s);
                }
            }
            "retention" => {
                if let Some(days) = field("days").and_then(Value::as_u64) {
                    s.settings.insert("retention".into(), json!(days));
                    self.save_settings(s);
                    prune_activity(s);
                    self.tell_settings(s);
                }
            }
            "clear-history" => {
                let _ = std::fs::remove_file(state().join("activity.jsonl"));
            }
            "locked" => {
                s.locked = crate::truthy(field("locked"));
                self.changed.notify_all();
            }
            "warm" => self.later(|me| me.prime()),
            "models" => {
                self.vision_changed(s);
                self.tell_settings(s);
                self.tell_status(s);
                self.later(|me| me.apply_loading());
            }
            "loading" => {
                let mode = string(field("mode"));
                if mode == "ready" || mode == "used" {
                    s.settings.insert("loading".into(), json!(mode));
                    self.save_settings(s);
                    self.tell_settings(s);
                    self.later(|me| me.apply_loading());
                }
            }
            "save-skill" => {
                let previous = field("previous").and_then(Value::as_str);
                let saved = skills::save(
                    &string(field("name")),
                    &string(field("description")),
                    field("temperature"),
                    &string(field("instructions")),
                    previous,
                );
                return Some(match saved {
                    Ok(skill) => {
                        self.tell_settings(s);
                        event("skill", json!({"name": skill.name}))
                    }
                    Err(error) => event("skill", json!({"error": error})),
                });
            }
            "delete-skill" => {
                if let Err(error) = skills::delete(&string(field("name"))) {
                    return Some(event("skill", json!({"error": error})));
                }
                self.tell_settings(s);
            }
            "provider-models" => {
                let provider = string(field("provider"));
                if !providers::providers().contains_key(&provider) {
                    return Some(event(
                        "provider-models",
                        json!({"provider": field("provider"), "error": tr("This provider is not supported.")}),
                    ));
                }
                let key = field("key").and_then(Value::as_str).unwrap_or("").to_string();
                self.later(move |me| me.list_provider(&provider, &key));
            }
            "add-model" => return Some(self.add_model(s, request)),
            "remove-model" => self.remove_model(s, &string(field("id"))),
            "chatgpt-sign-in" | "chatgpt-sign-out" => {
                if !providers::providers().contains_key("chatgpt") {
                    return Some(event(
                        "chatgpt",
                        json!({"error": tr("This provider is not supported.")}),
                    ));
                }
                if op == "chatgpt-sign-out" {
                    self.later(|me| me.sign_out());
                    return None;
                }
                if let Some(signin) = s.signin.take() {
                    signin.cancel();
                }
                let me = self.clone();
                return Some(
                    match SignIn::new(Box::new(move |state, error| me.signed_in(state, error))) {
                        Ok(signin) => {
                            let url = signin.url.clone();
                            s.signin = Some(signin);
                            event("chatgpt", json!({"url": url}))
                        }
                        Err(error) => event("chatgpt", json!({"error": error})),
                    },
                );
            }
            _ => {
                let named = request.get("op").map_or("None".to_string(), |op| string(Some(op)));
                return Some(event("error", json!({"text": format!("Unknown op {named}.")})));
            }
        }
        None
    }

    // Online models.

    fn list_provider(&self, provider: &str, key: &str) {
        let listed = (|| {
            let credential = if provider == "chatgpt" {
                chatgpt::access_token()?
            } else {
                Some(key.trim().to_string())
                    .filter(|k| !k.is_empty())
                    .or_else(|| providers::secret(provider))
                    .ok_or_else(|| tr("Enter the API key."))?
            };
            providers::list_models(provider, &credential)
        })();
        let mut s = self.lock();
        match listed {
            Ok(found) => self.emit(
                &mut s,
                "provider-models",
                json!({"provider": provider, "models": found}),
            ),
            Err(error) => self.emit(&mut s, "provider-models", json!({"provider": provider, "error": error})),
        }
    }

    fn add_model(self: &Arc<Self>, s: &mut State, request: &Map<String, Value>) -> Value {
        let provider = string(request.get("provider"));
        let model = request
            .get("model")
            .and_then(Value::as_str)
            .unwrap_or("")
            .trim()
            .to_string();
        if !providers::providers().contains_key(&provider) || model.is_empty() {
            return event("model-added", json!({"error": tr("Choose a provider and a model.")}));
        }
        let key = request
            .get("key")
            .and_then(Value::as_str)
            .unwrap_or("")
            .trim()
            .to_string();
        let ready = if provider == "chatgpt" {
            if s.account.is_some() {
                Ok(())
            } else {
                Err(tr("Continue with ChatGPT first."))
            }
        } else if !key.is_empty() {
            providers::keep_key(&provider, &key)
        } else if providers::secret(&provider).is_none() {
            Err(tr("Enter the API key."))
        } else {
            Ok(())
        };
        if let Err(error) = ready {
            return event("model-added", json!({"error": error}));
        }
        let name = first(request.get("name").and_then(Value::as_str).unwrap_or("").trim(), 60);
        let entry = providers::entry(&provider, &model, &name);
        let id = models::text(&entry, "id").to_string();
        let mut kept: Vec<Value> = models::own()
            .into_iter()
            .filter(|e| models::text(e, "id") != id)
            .collect();
        kept.push(entry);
        models::save_own(&kept);
        s.settings.insert("model".into(), json!(id));
        self.save_settings(s);
        self.tell_settings(s);
        self.tell_status(s);
        self.later(|me| me.apply_loading());
        event("model-added", json!({"id": id}))
    }

    fn remove_model(self: &Arc<Self>, s: &mut State, id: &str) {
        let mut kept = models::own();
        let Some(at) = kept.iter().position(|e| models::text(e, "id") == id) else {
            return;
        };
        let gone = kept.remove(at);
        models::save_own(&kept);
        let provider = models::text(&gone, "provider");
        let by_key = providers::providers().get(provider).is_some_and(|p| p["auth"] == "key");
        if by_key && !kept.iter().any(|e| models::text(e, "provider") == provider) {
            providers::forget(provider);
        }
        if s.settings.get("model").and_then(Value::as_str) == Some(id) {
            s.settings.insert("model".into(), json!(""));
            self.save_settings(s);
        }
        self.tell_settings(s);
        self.tell_status(s);
        self.later(|me| me.apply_loading());
    }

    fn signed_in(&self, state: &str, error: Option<String>) {
        let account = chatgpt::account();
        let mut s = self.lock();
        s.account = account;
        if s.signin.as_ref().is_some_and(|signin| signin.state == state) {
            s.signin = None;
        }
        let signed = s.account.is_some();
        self.emit(&mut s, "chatgpt", json!({"signedIn": signed, "error": error}));
        self.tell_settings(&mut s);
    }

    fn sign_out(self: &Arc<Self>) {
        let warning = chatgpt::sign_out();
        let mut s = self.lock();
        s.account = None;
        for entry in models::own()
            .iter()
            .filter(|e| models::text(e, "provider") == "chatgpt")
        {
            self.remove_model(&mut s, models::text(entry, "id"));
        }
        self.emit(&mut s, "chatgpt", json!({"signedIn": false, "error": warning}));
        self.tell_settings(&mut s);
    }

    // Conversations.

    fn send(&self, s: &mut State, request: &Map<String, Value>) -> Option<Value> {
        let said = string(request.get("text")).trim().to_string();
        if said.is_empty() {
            return None;
        }
        let mut id = request.get("id").and_then(Value::as_str).unwrap_or("").to_string();
        if !s.conversations.contains_key(&id) {
            id = new_id();
            let mut conversation =
                json!({"id": id, "title": title_of(&said), "created": now(), "updated": now(), "messages": []});
            if request.get("ephemeral") == Some(&json!(true)) {
                conversation["ephemeral"] = json!(true);
            }
            s.conversations.insert(id.clone(), conversation);
        }
        let message_id = new_id();
        let mut message = json!({"id": message_id, "role": "user", "text": said, "time": now(), "state": "queued"});
        let context = told_context(request.get("context"));
        if !context.is_empty() {
            message["context"] = Value::Object(context);
        }
        if request.get("spoken") == Some(&json!(true)) {
            message["spoken"] = json!(true);
        }
        let conversation = s.conversations.get_mut(&id).unwrap();
        conversation["messages"].as_array_mut().unwrap().push(message);
        conversation["updated"] = json!(now());
        let ephemeral = conversation.get("ephemeral") == Some(&json!(true));
        let conversation = conversation.clone();
        self.save(&conversation);
        s.queue.push_back((id.clone(), message_id.clone()));
        self.changed.notify_all();
        self.tell_conversations(s);
        self.tell_message(s, &id, &message_id);
        self.tell_status(s);
        Some(event(
            "sent",
            json!({"conversation": id, "message": message_id, "ephemeral": ephemeral}),
        ))
    }

    pub fn stop(&self, s: &mut State) {
        let Some((_, chat)) = &s.current else { return };
        if let Some(chat) = chat {
            chat.stop();
        }
        s.stopping = true;
        self.changed.notify_all();
    }

    fn answer(&self, s: &mut State, card: &str, choice: &str, spoken: bool) {
        let Some((_, message)) = find_card(s, card) else { return };
        if text(message, "state") != "proposed" || !["apply", "always", "decline"].contains(&choice) {
            return;
        }
        if spoken && (choice == "always" || choice == "apply" && text(message, "risk") != "change") {
            return;
        }
        let group = text(message, "group").to_string();
        if choice == "always" && GROUPS.contains(&group.as_str()) && !Self::granted(s, &group) {
            self.grant(s, &group);
        }
        if let Some((_, message)) = find_card_mut(s, card) {
            if spoken {
                message["answered"] = json!("voice");
            }
            message["choice"] = json!(choice);
        }
        self.changed.notify_all();
    }

    fn run_undo(&self, s: &mut State, card: &str) {
        let undo = s.undo.remove(card);
        let Some((conversation, message)) = find_card(s, card) else {
            return;
        };
        let (Some(undo), "done") = (undo, text(message, "state")) else {
            return;
        };
        let (name, title) = (text(message, "name").to_string(), text(message, "title").to_string());
        let undone = undo();
        if undone.is_ok() {
            self.log("undo", json!({"action": name, "title": title}));
        }
        if let Some((_, message)) = find_card_mut(s, card) {
            match undone {
                Ok(()) => message["state"] = json!("undone"),
                Err(error) => message["error"] = json!(format!("Couldn't undo: {error}")),
            }
            message.as_object_mut().unwrap().remove("undoable");
        }
        self.save_id(s, &conversation);
        let message = text(find_card(s, card).unwrap().1, "id").to_string();
        self.tell_message(s, &conversation, &message);
    }

    /// An ephemeral conversation, gone with what it waited on; the activity
    /// log keeps what was done.
    fn forget(&self, s: &mut State, id: &str) {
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

    fn delete(&self, s: &mut State, id: &str) {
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

    fn restore(&self, s: &mut State, id: &str) {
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

    fn search(&self, s: &State, query: &str) -> Vec<Value> {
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
fn settle(conversation: &mut Value) {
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

/// The activity log, without what is older than its days.
fn prune_activity(s: &State) {
    let days = s.settings.get("retention").and_then(Value::as_f64).unwrap_or(30.0);
    let path = state().join("activity.jsonl");
    let Ok(log) = std::fs::read_to_string(&path)
        .map_err(drop)
        .and_then(|l| if days == 0.0 { Err(()) } else { Ok(l) })
    else {
        return;
    };
    let cutoff = now() - days * 86400.0;
    let kept: String = log
        .lines()
        .filter(|line| {
            serde_json::from_str::<Value>(line)
                .ok()
                .and_then(|v| v.get("time").and_then(Value::as_f64))
                .unwrap_or(0.0)
                >= cutoff
        })
        .map(|line| format!("{line}\n"))
        .collect();
    let _ = std::fs::write(path, kept);
}

/// Deleted conversations past the time to restore them.
fn purge() {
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

pub fn messages_mut<'a>(s: &'a mut State, conversation: &str) -> Option<&'a mut Vec<Value>> {
    s.conversations
        .get_mut(conversation)?
        .get_mut("messages")?
        .as_array_mut()
}

pub fn message_in<'a>(s: &'a State, conversation: &str, id: &str) -> Option<&'a Value> {
    s.conversations.get(conversation)?["messages"]
        .as_array()?
        .iter()
        .find(|m| text(m, "id") == id)
}

pub fn message_mut<'a>(s: &'a mut State, conversation: &str, id: &str) -> Option<&'a mut Value> {
    messages_mut(s, conversation)?.iter_mut().find(|m| text(m, "id") == id)
}

/// A card, by its id: its conversation, and it.
fn find_card<'a>(s: &'a State, card: &str) -> Option<(String, &'a Value)> {
    s.conversations.iter().find_map(|(id, c)| {
        c["messages"]
            .as_array()?
            .iter()
            .find(|m| text(m, "id") == card && text(m, "role") == "action")
            .map(|m| (id.clone(), m))
    })
}

fn find_card_mut<'a>(s: &'a mut State, card: &str) -> Option<(String, &'a mut Value)> {
    s.conversations.iter_mut().find_map(|(id, c)| {
        c.get_mut("messages")?
            .as_array_mut()?
            .iter_mut()
            .find(|m| text(m, "id") == card && text(m, "role") == "action")
            .map(|m| (id.clone(), m))
    })
}

/// The prompt's model, for what the prompt is told before the conversation.
pub fn before_conversation(entry: &Value) -> Before {
    (
        models::text(entry, "id").to_string(),
        prompt::prompt(Some(entry)),
        actions::tools(),
    )
}
