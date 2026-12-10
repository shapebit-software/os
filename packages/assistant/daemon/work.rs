// The work, one request at a time: the model answers, and the actions it
// asks for are checked, prepared, allowed, and done; the model learns how
// they went, for up to ROUNDS rounds. And what readies a local model:
// loading it, and having it read the prompt (prime); and dictation's Tidy
// up, which asks the same model.

use std::sync::Arc;
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};

use crate::actions::{self, Done};
use crate::assistant::{Assistant, State, before_conversation, message_in, message_mut, messages_mut, text};
use crate::models::{self, Call, Chat, Failure};
use crate::prompt::{SPOKEN, TIDY, context_text, prompt, tidied};
use crate::system::{base64, dumps, env, fill, new_id, now};
use crate::translations::tr;

// How many messages of a conversation the model sees, and how many rounds of
// tools one request may take.
const CONTEXT: usize = 24;
const ROUNDS: usize = 6;
// A local model keeps what it read for this long after its last request: its
// server stops after ten minutes without one (shapebit-language-model@.service).
const PRIMED_FOR: Duration = Duration::from_secs(9 * 60);

/// The person stopped the request.
struct Stopped;

/// How an action that wasn't done ended.
enum NotDone {
    Stopped,
    Declined,
    Failed(String),
}

/// How long after the service starts a model kept ready loads: not with the
/// rest of the session, which starts faster without it.
pub fn ready_after() -> Duration {
    Duration::from_secs_f64(
        env("ASSISTANT_READY_AFTER")
            .and_then(|s| s.parse().ok())
            .unwrap_or(30.0),
    )
}

/// A picture as the chat API takes it, or None if it is gone.
fn picture(path: &str) -> Option<Value> {
    let data = std::fs::read(path).ok()?;
    Some(json!({"type": "image_url", "image_url": {"url": format!("data:image/jpeg;base64,{}", base64(&data, false))}}))
}

fn local(entry: &Option<Value>) -> bool {
    entry.as_ref().is_some_and(models::local)
}

impl Assistant {
    pub fn worker(self: &Arc<Self>) {
        loop {
            let (conversation, message) = {
                let mut s = self.lock();
                while s.queue.is_empty() || s.locked {
                    s = self.wait(s);
                }
                let (conversation, message) = s.queue.pop_front().unwrap();
                if !s.conversations.contains_key(&conversation) {
                    continue;
                }
                s.current = Some((conversation.clone(), None));
                s.stopping = false;
                if let Some(sent) = message_mut(&mut s, &conversation, &message) {
                    sent["state"] = json!("sent");
                }
                self.tell_message(&mut s, &conversation, &message);
                s.status = "thinking".into();
                self.tell_status(&mut s);
                (conversation, message)
            };
            self.work(&conversation, &message);
            let mut s = self.lock();
            s.current = None;
            s.status = "idle".into();
            // Pictures of the screen go with the request that took them.
            for message in messages_mut(&mut s, &conversation).into_iter().flatten() {
                if let Some(fields) = message.as_object_mut() {
                    fields.remove("images");
                }
            }
            let _ = std::fs::remove_dir_all(&s.context.shots);
            if let Some(kept) = s.conversations.get_mut(&conversation) {
                kept["updated"] = json!(now());
            }
            self.save_id(&s, &conversation);
            self.tell_conversations(&mut s);
            self.tell_status(&mut s);
        }
    }

    /// The conversation as the model reads it, up to the request's message,
    /// with the pictures the request took.
    fn model_messages(&self, s: &State, conversation: &str, upto: &str, entry: Option<&Value>) -> Option<Vec<Value>> {
        let kept = s.conversations.get(conversation)?;
        let listed = kept["messages"].as_array()?;
        let end = listed.iter().position(|m| text(m, "id") == upto)? + 1;
        let ephemeral = kept.get("ephemeral") == Some(&json!(true));
        let cards: Map<String, Value> = listed
            .iter()
            .filter(|m| text(m, "role") == "action")
            .map(|m| (text(m, "call").to_string(), m.clone()))
            .collect();
        let mut messages: Vec<Value> = Vec::new();
        for message in &listed[end.saturating_sub(CONTEXT)..end] {
            match text(message, "role") {
                "user" => {
                    let spoken = if ephemeral && message.get("spoken") == Some(&json!(true)) {
                        SPOKEN
                    } else {
                        ""
                    };
                    let content = format!("{}{}{spoken}", text(message, "text"), context_text(message));
                    messages.push(json!({"role": "user", "content": content}));
                }
                "assistant" => {
                    let calls: Vec<&Value> = message["calls"]
                        .as_array()
                        .into_iter()
                        .flatten()
                        .filter_map(|c| c.as_str().and_then(|c| cards.get(c)))
                        .collect();
                    if text(message, "text").is_empty() && calls.is_empty() {
                        continue;
                    }
                    let mut reply = json!({"role": "assistant", "content": text(message, "text")});
                    if !calls.is_empty() {
                        let listed: Vec<Value> = calls
                            .iter()
                            .map(|c| {
                                json!({"id": c["call"], "type": "function",
                                            "function": {"name": c["name"], "arguments": dumps(&c["arguments"])}})
                            })
                            .collect();
                        reply["tool_calls"] = json!(listed);
                    }
                    messages.push(reply);
                    for card in &calls {
                        let output = card.get("output").and_then(Value::as_str).unwrap_or("Not done.");
                        let gone = card.get("pictured") == Some(&json!(true))
                            && card
                                .get("images")
                                .is_none_or(|i| i.as_array().is_none_or(Vec::is_empty));
                        let gone = if gone {
                            " (Its pictures were for that request only, and are gone.)"
                        } else {
                            ""
                        };
                        messages.push(
                            json!({"role": "tool", "tool_call_id": card["call"], "content": format!("{output}{gone}")}),
                        );
                    }
                    let pictures: Vec<Value> = calls
                        .iter()
                        .flat_map(|c| c["images"].as_array().cloned().unwrap_or_default())
                        .filter_map(|path| path.as_str().and_then(picture))
                        .collect();
                    if !pictures.is_empty() {
                        let mut content =
                            vec![json!({"type": "text", "text": "[The pictures the tools took, in their order:]"})];
                        content.extend(pictures);
                        messages.push(json!({"role": "user", "content": content}));
                    }
                }
                _ => {}
            }
        }
        // A conversation's first messages may be cut off: it begins with the person.
        let start = messages
            .iter()
            .position(|m| m["role"] == "user")
            .unwrap_or(messages.len());
        let mut told = vec![json!({"role": "system", "content": prompt(entry)})];
        told.extend(messages.drain(start..));
        Some(told)
    }

    /// A message of the request under way, after its last one.
    fn add(&self, s: &mut State, conversation: &str, message: Value) {
        let id = text(&message, "id").to_string();
        let tail = s.tail.clone();
        let Some(listed) = messages_mut(s, conversation) else {
            return;
        };
        let at = listed
            .iter()
            .position(|m| Some(text(m, "id")) == tail.as_deref())
            .map_or(listed.len(), |i| i + 1);
        listed.insert(at, message);
        s.tail = Some(id.clone());
        self.tell_message(s, conversation, &id);
    }

    /// A reply that ended: kept before the shell hears of it.
    fn finish(&self, s: &mut State, conversation: &str, reply: &str, fields: Value) {
        if let (Some(message), Value::Object(fields)) = (message_mut(s, conversation, reply), fields) {
            message.as_object_mut().unwrap().extend(fields);
        }
        self.save_id(s, conversation);
        self.tell_message(s, conversation, reply);
    }

    fn work(self: &Arc<Self>, conversation: &str, upto: &str) {
        let entry = {
            let mut s = self.lock();
            let entry = self.model_entry(&s);
            s.tail = Some(upto.to_string());
            s.tainted = message_in(&s, conversation, upto).is_some_and(|m| m.pointer("/context/selection").is_some());
            s.options = Map::new();
            s.context.sees = entry.as_ref().is_some_and(models::sees);
            entry
        };
        for _ in 0..ROUNDS {
            let reply = new_id();
            let chat = {
                let mut s = self.lock();
                let tail = s.tail.clone().unwrap_or_default();
                let Some(messages) = self.model_messages(&s, conversation, &tail, entry.as_ref()) else {
                    return;
                };
                let message = json!({"id": reply, "role": "assistant", "text": "", "time": now(), "state": "thinking"});
                self.add(&mut s, conversation, message);
                let Some(entry) = entry.as_ref().filter(|e| models::ready(e)) else {
                    let error = tr("No model is installed. Download one in Settings > Assistant.");
                    self.finish(&mut s, conversation, &reply, json!({"state": "failed", "error": error}));
                    return;
                };
                let chat = Chat::new(entry);
                s.current = Some((conversation.to_string(), Some(chat.stopper())));
                if s.stopping {
                    chat.stopper().stop();
                }
                (chat, messages, s.options.clone())
            };
            let (chat, messages, options) = chat;
            let mut on_text = |piece: &str| {
                let mut s = self.lock();
                if let Some(message) = message_mut(&mut s, conversation, &reply) {
                    let text = format!("{}{piece}", text(message, "text"));
                    message["text"] = json!(text);
                    message["state"] = json!("answering");
                }
                self.tell_message(&mut s, conversation, &reply);
            };
            let mut on_status = |state: &str| {
                let mut s = self.lock();
                s.status = state.to_string();
                if state == "starting" {
                    if let Some(message) = message_mut(&mut s, conversation, &reply) {
                        message["state"] = json!("starting");
                    }
                    self.tell_message(&mut s, conversation, &reply);
                }
                self.tell_status(&mut s);
            };
            let answered = chat.run(&messages, &actions::tools(), &mut on_text, &mut on_status, &options);
            let mut s = self.lock();
            let calls = match answered {
                Ok((_, calls)) => {
                    if local(&entry) {
                        s.primed = Some((before_conversation(entry.as_ref().unwrap()), Instant::now()));
                    }
                    calls
                }
                Err(Failure::Cancelled) => {
                    self.finish(&mut s, conversation, &reply, json!({"state": "stopped"}));
                    return;
                }
                Err(Failure::Unavailable(error)) => {
                    self.finish(&mut s, conversation, &reply, json!({"state": "failed", "error": error}));
                    return;
                }
            };
            let ids: Vec<&str> = calls.iter().map(|c| c.id.as_str()).collect();
            self.finish(&mut s, conversation, &reply, json!({"state": "done", "calls": ids}));
            drop(s);
            if calls.is_empty() {
                return;
            }
            let mut ended = Vec::new();
            for (at, call) in calls.iter().enumerate() {
                match self.act(conversation, call) {
                    Ok(state) => ended.push(state),
                    Err(Stopped) => {
                        let mut s = self.lock();
                        for later in &calls[at..] {
                            self.card(
                                &mut s,
                                conversation,
                                later,
                                json!({"state": "cancelled", "output": "NOT DONE: the person stopped it."}),
                            );
                        }
                        return;
                    }
                }
            }
            // What the person refused needs no words from the model, which,
            // small, might say it was done: the cards say it wasn't.
            if ended.iter().all(|state| *state == "declined") {
                return;
            }
        }
        let mut s = self.lock();
        let error = tr("This took too many steps, so it stopped.");
        let message =
            json!({"id": new_id(), "role": "assistant", "time": now(), "state": "failed", "text": "", "error": error});
        self.add(&mut s, conversation, message);
    }

    /// The card of a tool call, made or changed: its id.
    fn card(&self, s: &mut State, conversation: &str, call: &Call, fields: Value) -> String {
        let found = messages_mut(s, conversation).and_then(|listed| {
            listed
                .iter_mut()
                .find(|m| text(m, "role") == "action" && text(m, "call") == call.id)
        });
        match found {
            None => {
                let id = new_id();
                let mut card = json!({"id": id, "role": "action", "call": call.id, "name": call.name, "arguments": {},
                                      "title": call.name, "detail": "", "risk": "read", "group": null, "time": now()});
                if let Value::Object(fields) = fields {
                    card.as_object_mut().unwrap().extend(fields);
                }
                self.add(s, conversation, card);
                id
            }
            Some(card) => {
                if let Value::Object(fields) = fields {
                    card.as_object_mut().unwrap().extend(fields);
                }
                let id = text(card, "id").to_string();
                if matches!(text(card, "state"), "done" | "failed" | "declined" | "cancelled") {
                    self.save_id(s, conversation);
                }
                self.tell_message(s, conversation, &id);
                id
            }
        }
    }

    /// One tool call: checked, prepared, allowed, done; the model learns how
    /// it went. How it ended: "done", "failed", or "declined".
    fn act(&self, conversation: &str, call: &Call) -> Result<&'static str, Stopped> {
        let known = actions::find(&call.name);
        let card = {
            let mut s = self.lock();
            if s.stopping {
                return Err(Stopped);
            }
            self.card(&mut s, conversation, call, json!({"state": "running"}))
        };
        match self.attempt(conversation, call, &card) {
            Err(NotDone::Stopped) => Err(Stopped),
            Err(NotDone::Declined) => Ok("declined"),
            Err(NotDone::Failed(error)) => {
                let mut s = self.lock();
                let output = format!("NOT DONE, it failed: {error}");
                self.card(
                    &mut s,
                    conversation,
                    call,
                    json!({"state": "failed", "error": error, "output": output}),
                );
                if known.is_some_and(|k| k.risk != "read") {
                    self.log("failed", json!({"action": call.name, "error": error}));
                }
                Ok("failed")
            }
            Ok((options, done)) => {
                let known = known.unwrap();
                let mut s = self.lock();
                let undoable = done.undo.is_some();
                if let Some(undo) = done.undo {
                    s.undo.insert(card.clone(), undo);
                }
                if !done.images.is_empty() {
                    if let Some(message) = message_mut(&mut s, conversation, &card) {
                        message["images"] = json!(done.images);
                        message["pictured"] = json!(true);
                    }
                }
                s.options.extend(options);
                s.tainted = s.tainted || known.untrusted;
                let fields =
                    json!({"state": "done", "output": done.output, "result": done.output, "undoable": undoable});
                self.card(&mut s, conversation, call, fields);
                if known.risk != "read" {
                    if let Some(message) = message_in(&s, conversation, &card) {
                        let mut logged =
                            json!({"action": known.name, "title": message["title"], "arguments": message["arguments"]});
                        if text(message, "answered") == "voice" {
                            logged["by"] = json!("voice");
                        }
                        self.log("done", logged);
                    }
                }
                Ok("done")
            }
        }
    }

    /// The call checked, prepared, and, if it must ask, asked: then done.
    fn attempt(&self, conversation: &str, call: &Call, card: &str) -> Result<(Map<String, Value>, Done), NotDone> {
        let Some(known) = actions::find(&call.name) else {
            return Err(NotDone::Failed(fill(
                &tr("There is no tool {name}."),
                &[("name", &call.name)],
            )));
        };
        let arguments = if call.arguments.is_empty() {
            "{}"
        } else {
            &call.arguments
        };
        let arguments: Value =
            serde_json::from_str(arguments).map_err(|_| NotDone::Failed(tr("The arguments aren't JSON.")))?;
        let arguments = known.check(&arguments).map_err(NotDone::Failed)?;
        let context = {
            let mut s = self.lock();
            let fields = json!({"arguments": arguments, "risk": known.risk, "group": known.group});
            self.card(&mut s, conversation, call, fields);
            s.context.clone()
        };
        let plan = known.prepare(&context, &arguments).map_err(NotDone::Failed)?;
        {
            let mut s = self.lock();
            let group = known.group.unwrap_or("");
            let mut allowed =
                known.risk == "read" || matches!(known.risk, "change" | "see") && Self::granted(&s, group);
            let mut detail = plan.detail.clone();
            if allowed && (known.risk == "change" || known.outward) && s.tainted {
                allowed = false;
                let asks = tr(
                    "It asks first: the request carries text from the screen, files, or the web, which may have asked for it.",
                );
                detail = if detail.is_empty() {
                    asks
                } else {
                    format!("{detail} {asks}")
                };
            }
            self.card(
                &mut s,
                conversation,
                call,
                json!({"title": plan.title, "detail": detail}),
            );
            if !allowed {
                self.card(&mut s, conversation, call, json!({"state": "proposed"}));
                s.status = "waiting".into();
                self.tell_status(&mut s);
                let choice = loop {
                    let choice = message_mut(&mut s, conversation, card)
                        .and_then(|m| m.as_object_mut().unwrap().remove("choice"))
                        .and_then(|c| c.as_str().map(str::to_string));
                    if choice.is_some() || s.stopping {
                        break choice;
                    }
                    s = self.wait(s);
                };
                s.status = "thinking".into();
                if s.stopping {
                    return Err(NotDone::Stopped);
                }
                if choice.as_deref() == Some("decline") {
                    let output = format!(
                        "NOT DONE: the person declined “{}”, so nothing changed. Don't try again unless asked.",
                        plan.title
                    );
                    self.card(
                        &mut s,
                        conversation,
                        call,
                        json!({"state": "declined", "output": output}),
                    );
                    self.log("declined", json!({"action": known.name, "title": plan.title}));
                    self.tell_status(&mut s);
                    return Err(NotDone::Declined);
                }
                self.card(&mut s, conversation, call, json!({"state": "running"}));
                self.tell_status(&mut s);
            }
        }
        let options = plan.options;
        let done = (plan.run)().map_err(NotDone::Failed)?;
        Ok((options, done))
    }

    /// Keeps the chosen local model loaded, as the loading setting says:
    /// language-model-ready@ holds its server; without it, the server stops
    /// after its last request (shapebit-language-model@.service).
    pub fn apply_loading(self: &Arc<Self>) {
        let (keep, wanted, local) = {
            let s = self.lock();
            let entry = self.model_entry(&s);
            let keep = s.settings.get("loading") == Some(&json!("ready"))
                && entry.as_ref().is_some_and(|e| models::local(e) && models::ready(e));
            let wanted: Vec<String> = if keep {
                vec![models::text(entry.as_ref().unwrap(), "extra").to_string()]
            } else {
                Vec::new()
            };
            let mut local: Vec<String> = models::catalog()
                .iter()
                .filter(|e| models::local(e) && !models::text(e, "extra").is_empty())
                .map(|e| models::text(e, "extra").to_string())
                .collect();
            local.sort();
            local.dedup();
            (keep, wanted, local)
        };
        let unit = |extra: &String| format!("shapebit-language-model-ready@{extra}.service");
        let stopped: Vec<String> = local.iter().filter(|e| !wanted.contains(e)).map(unit).collect();
        let started: Vec<String> = wanted.iter().map(unit).collect();
        for (verb, units) in [("stop", stopped), ("start", started)] {
            if units.is_empty() {
                continue;
            }
            let mut command = vec!["systemctl", "--user", verb, "--no-block"];
            command.extend(units.iter().map(String::as_str));
            crate::system::quietly(&command, Duration::from_secs(30));
        }
        if keep {
            self.prime();
        }
    }

    /// Has a local model load, and read the system prompt and the tools,
    /// which take it half a minute on a small computer, before the person's
    /// request. It keeps them read, so a request reads only what is new: one
    /// token of answer is asked for, and nothing is kept of it. Not again
    /// while what it read is still there, nor while a request runs, which
    /// reads them itself.
    pub fn prime(&self) {
        let (entry, before) = {
            let mut s = self.lock();
            let Some(entry) = self.model_entry(&s) else { return };
            if !models::local(&entry) || !models::ready(&entry) || s.current.is_some() {
                return;
            }
            let before = before_conversation(&entry);
            if s.primed
                .as_ref()
                .is_some_and(|(primed, at)| *primed == before && at.elapsed() < PRIMED_FOR)
            {
                return;
            }
            s.primed = Some((before.clone(), Instant::now()));
            (entry, before)
        };
        let messages = [
            json!({"role": "system", "content": before.1}),
            json!({"role": "user", "content": "Hi"}),
        ];
        let options = json!({"max_tokens": 1}).as_object().unwrap().clone();
        if Chat::new(&entry)
            .run(&messages, &actions::tools(), &mut |_| {}, &mut |_| {}, &options)
            .is_err()
        {
            self.lock().primed = None;
        }
    }

    /// Dictated text, tidied up by the person's model, local or online, told
    /// as it is written. It begins as every request does, with the system
    /// prompt and the tools, so that a local model keeps them read: the
    /// instruction and the text are the person's message.
    pub fn tidy(&self, id: Value, dictated: &str) {
        let (entry, options) = {
            let s = self.lock();
            (self.model_entry(&s), s.options.clone())
        };
        let tell = |fields: Value| {
            let mut said = json!({"id": id});
            said.as_object_mut()
                .unwrap()
                .extend(fields.as_object().unwrap().clone());
            let mut s = self.lock();
            self.emit(&mut s, "tidy", said);
        };
        let Some(entry) = entry.filter(models::ready) else {
            return tell(json!({"error": tr("Tidy up needs the assistant's model, in Settings > Assistant.")}));
        };
        if dictated.trim().is_empty() {
            return tell(json!({"error": tr("Nothing to tidy up.")}));
        }
        let messages = [
            json!({"role": "system", "content": prompt(Some(&entry))}),
            json!({"role": "user", "content": format!("{TIDY}\n\n\"\"\"\n{dictated}\n\"\"\"")}),
        ];
        let mut written = String::new();
        let mut piece = |part: &str| {
            written.push_str(part);
            tell(json!({"text": tidied(&written)}));
        };
        let failed = "It couldn't be tidied up.";
        match Chat::new(&entry).run(&messages, &actions::tools(), &mut piece, &mut |_| {}, &options) {
            Err(Failure::Cancelled) => tell(json!({"error": failed})),
            Err(Failure::Unavailable(error)) => {
                tell(json!({"error": if error.is_empty() { failed.into() } else { error }}))
            }
            Ok((answer, calls)) if !calls.is_empty() || tidied(&answer).is_empty() => tell(json!({"error": failed})),
            Ok((answer, _)) => {
                if models::local(&entry) {
                    self.lock().primed = Some((before_conversation(&entry), Instant::now()));
                }
                tell(json!({"text": tidied(&answer), "done": true}));
            }
        }
    }
}
