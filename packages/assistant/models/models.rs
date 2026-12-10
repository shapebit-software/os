// The language models the assistant can use, and how it talks to them.
//
// A model speaks one of three chat APIs (apis.rs). The assistant hands every
// one the conversation as the chat API has it, so a new model, on this
// computer or online, is one entry in a catalog:
//
// - inference/models.json, from the OS, installed to
//   /usr/share/shapebit/assistant/models.json ($ASSISTANT_MODELS in tests):
//   the local models, each an extra (packages/extras), run by llama-server on
//   demand (shapebit-language-model@.socket).
// - $XDG_CONFIG_HOME/assistant/models.json: the person's own, the online ones
//   that Settings > Assistant > Models adds (providers.rs). Their key, or the
//   ChatGPT sign-in, is in the keyring, never in a file.
//
// An entry: {"id", "name", "mark": one letter, "color": "#rrggbb",
// "where": "local" or "online", "extra": the extra that holds model.gguf
// (local), "provider": an online provider's id (providers.rs), "api": "chat",
// "anthropic", or "responses" ("chat" if none), "url": the API's base, such
// as https://api.example.com/v1 (online), "model": the name the API knows it
// by, "key": true if it needs an API key kept for the model itself,
// "options": what else every request sends, such as {"temperature": 0.2},
// "prompt": what the model needs told beyond the assistant's own prompt,
// "vision": true if it reads pictures (online)}.
//
// A local model reads pictures once the extra of its vision projector, its
// own extra's id with "-vision", holds mmproj.gguf; shapebit-llama-server@.service
// loads it.

use std::path::PathBuf;
use std::sync::Arc;
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};

use crate::apis::{self, Reader, of_plan, plan_error};
use crate::http::{self, Request, Stopper, Target, Url};
use crate::providers;
use crate::system::{self, config, env, fill, first, read_json, runtime};
use crate::translations::tr;

const TIMEOUT: Duration = Duration::from_secs(300);

/// Why a request to a model ended without an answer.
#[derive(Debug)]
pub enum Failure {
    Cancelled,
    /// The model can't be reached; the message is for people.
    Unavailable(String),
}

/// A tool call the model asks for.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Call {
    pub id: String,
    pub name: String,
    pub arguments: String,
}

fn vendor() -> PathBuf {
    env("ASSISTANT_MODELS")
        .map(PathBuf::from)
        .filter(|p| p.exists())
        .unwrap_or_else(|| PathBuf::from("/usr/share/shapebit/assistant/models.json"))
}

fn extras() -> PathBuf {
    PathBuf::from(env("EXTRAS_DIR").unwrap_or_else(|| "/var/lib/shapebit/extras".into()))
}

fn own_path() -> PathBuf {
    config().join("assistant").join("models.json")
}

fn entries(path: &std::path::Path) -> Vec<Value> {
    read_json(path)
        .and_then(|v| v.as_array().cloned())
        .unwrap_or_default()
        .into_iter()
        .filter(|e| {
            e.get("id")
                .is_some_and(|id| !id.is_null() && id != "" && id != false && id != 0)
        })
        .collect()
}

pub fn text<'a>(entry: &'a Value, key: &str) -> &'a str {
    entry.get(key).and_then(Value::as_str).unwrap_or("")
}

fn id(entry: &Value) -> String {
    match &entry["id"] {
        Value::String(id) => id.clone(),
        other => other.to_string(),
    }
}

/// The OS's models, then the person's; a person's entry replaces one with its id.
pub fn catalog() -> Vec<Value> {
    let known = providers::providers();
    let mut found = Map::new();
    for (own, listed) in [(false, entries(&vendor())), (true, entries(&own_path()))] {
        for mut entry in listed {
            let provider = text(&entry, "provider");
            if !provider.is_empty() && !known.contains_key(provider) {
                continue;
            }
            entry["own"] = json!(own);
            found.insert(id(&entry), entry);
        }
    }
    found.into_values().collect()
}

/// The person's catalog.
pub fn own() -> Vec<Value> {
    entries(&own_path())
}

/// The person's catalog, written whole.
pub fn save_own(listed: &[Value]) {
    let kept: Vec<Value> = listed
        .iter()
        .map(|e| {
            let mut e = e.clone();
            if let Some(fields) = e.as_object_mut() {
                fields.remove("own");
            }
            e
        })
        .collect();
    let _ = system::write_json(&own_path(), &json!(kept), true);
}

pub fn local(entry: &Value) -> bool {
    text(entry, "where") == "local"
}

pub fn ready(entry: &Value) -> bool {
    if local(entry) {
        return extras().join(text(entry, "extra")).join("model.gguf").is_file();
    }
    !text(entry, "url").is_empty()
}

/// Whether the model reads pictures.
pub fn sees(entry: &Value) -> bool {
    if local(entry) {
        return extras()
            .join(format!("{}-vision", text(entry, "extra")))
            .join("mmproj.gguf")
            .is_file();
    }
    entry.get("vision") == Some(&json!(true))
}

/// What the shell shows of a model.
pub fn describe(entry: &Value) -> Value {
    let name = entry.get("name").cloned().unwrap_or_else(|| entry["id"].clone());
    let mark = entry.get("mark").cloned().unwrap_or_else(|| {
        json!(
            entry
                .get("name")
                .and_then(Value::as_str)
                .map_or("?".to_string(), |n| first(n, 1))
        )
    });
    json!({
        "id": entry["id"], "name": name, "mark": mark,
        "color": entry.get("color").cloned().unwrap_or(json!("#6b6f80")),
        "where": entry.get("where").cloned().unwrap_or(json!("online")),
        "extra": entry.get("extra").cloned().unwrap_or(Value::Null),
        "ready": ready(entry), "sees": sees(entry),
        "provider": entry.get("provider").cloned().unwrap_or(Value::Null),
        "model": entry.get("model").cloned().unwrap_or(Value::Null),
        "own": entry.get("own").cloned().unwrap_or(json!(false)),
    })
}

fn name(entry: &Value) -> String {
    match entry.get("name") {
        Some(Value::String(name)) => name.clone(),
        _ => id(entry),
    }
}

/// The credential an online model is asked with, or None.
fn key(entry: &Value) -> Result<Option<String>, Failure> {
    let provider = text(entry, "provider");
    let known = providers::providers();
    if !provider.is_empty() && !known.contains_key(provider) {
        return Err(Failure::Unavailable(tr("This provider is not supported.")));
    }
    if provider == "chatgpt" {
        return providers::chatgpt_token().map(Some).map_err(Failure::Unavailable);
    }
    if !provider.is_empty() {
        return match providers::secret(provider) {
            Some(found) => Ok(Some(found)),
            None => Err(Failure::Unavailable(fill(
                &tr("{model} needs its API key; add it again in Settings > Assistant > Models."),
                &[("model", &name(entry))],
            ))),
        };
    }
    if entry.get("key") != Some(&json!(true)) {
        return Ok(None);
    }
    let found = system::run(
        &["secret-tool", "lookup", "assistant-model", &id(entry)],
        None,
        Duration::from_secs(10),
    );
    match found {
        Ok(found) if found.success && !found.stdout.trim().is_empty() => Ok(Some(found.stdout.trim().to_string())),
        _ => Err(Failure::Unavailable(fill(
            &tr("{model} needs an API key, and none is saved."),
            &[("model", &name(entry))],
        ))),
    }
}

/// Where a local model listens; systemd starts the server on the first request.
fn local_socket(entry: &Value) -> PathBuf {
    if let Some(socket) = entry.get("socket").and_then(Value::as_str) {
        return PathBuf::from(socket);
    }
    let extra = text(entry, "extra");
    let path = runtime().join(format!("language-model-{extra}.sock"));
    if !path.exists() {
        system::quietly(
            &[
                "systemctl",
                "--user",
                "start",
                &format!("shapebit-language-model@{extra}.socket"),
            ],
            Duration::from_secs(30),
        );
    }
    path
}

/// How long a local model may take to load, after its first request; online
/// ones answer at once or not at all.
fn startup() -> Duration {
    Duration::from_secs_f64(
        env("ASSISTANT_MODEL_STARTUP")
            .and_then(|s| s.parse().ok())
            .unwrap_or(120.0),
    )
}

/// One streamed request; its stopper, from another thread, ends it at once.
pub struct Chat {
    entry: Value,
    stopper: Arc<Stopper>,
}

impl Chat {
    pub fn new(entry: &Value) -> Self {
        Chat {
            entry: entry.clone(),
            stopper: Arc::default(),
        }
    }

    pub fn stopper(&self) -> Arc<Stopper> {
        self.stopper.clone()
    }

    fn cancelled(&self) -> Result<(), Failure> {
        if self.stopper.stopped() {
            Err(Failure::Cancelled)
        } else {
            Ok(())
        }
    }

    /// Posts the request; a local model still starting is waited for.
    fn open(&self, body: &[u8], on_status: &mut dyn FnMut(&str), endpoint: &str) -> Result<http::Response, Failure> {
        let mut headers = vec![
            ("Content-Type", "application/json".to_string()),
            ("Accept", "text/event-stream".into()),
        ];
        match key(&self.entry)? {
            Some(key) if text(&self.entry, "api") == "anthropic" => {
                headers.push(("x-api-key", key));
                headers.push(("anthropic-version", providers::ANTHROPIC_VERSION.into()));
            }
            Some(key) => headers.push(("Authorization", format!("Bearer {key}"))),
            None => {}
        }
        let local = local(&self.entry);
        let socket = local.then(|| local_socket(&self.entry));
        let path = format!("/v1{endpoint}");
        let url = if local {
            None
        } else {
            Some(
                Url::parse(&format!("{}{endpoint}", text(&self.entry, "url").trim_end_matches('/'))).ok_or_else(
                    || Failure::Unavailable(fill(&tr("Couldn't reach {model}."), &[("model", &name(&self.entry))])),
                )?,
            )
        };
        let deadline = Instant::now() + startup();
        let mut told = false;
        loop {
            self.cancelled()?;
            let target = match (&socket, &url) {
                (Some(socket), _) => Target::Unix(socket.clone(), &path),
                (_, Some(url)) => Target::Url(url),
                _ => unreachable!(),
            };
            let mut request = Request::post(target, body, TIMEOUT);
            request.headers = headers.clone();
            request.stopper = Some(&self.stopper);
            let reply = http::send(request).ok();
            match reply {
                Some(reply) if reply.status == 200 => return Ok(reply),
                Some(mut reply) if reply.status != 503 => {
                    let mut detail = String::from_utf8_lossy(&reply.read(2000).unwrap_or_default()).into_owned();
                    let said: Option<Value> = serde_json::from_str(&detail).ok();
                    let error = said
                        .as_ref()
                        .filter(|s| s.is_object())
                        .map(|s| s.get("error").unwrap_or(s));
                    let mut code = String::new();
                    match error {
                        Some(Value::Object(error)) => {
                            let field = |k: &str| error.get(k).and_then(Value::as_str).filter(|s| !s.is_empty());
                            code = field("code").or(field("type")).unwrap_or("").to_string();
                            detail = field("message")
                                .or(field("detail"))
                                .map(str::to_string)
                                .unwrap_or(detail);
                        }
                        Some(Value::String(error)) => detail = error.clone(),
                        _ => {}
                    }
                    if of_plan(&code) {
                        return Err(Failure::Unavailable(plan_error(&code, &detail)));
                    }
                    let model = name(&self.entry);
                    if reply.status == 401 || reply.status == 403 {
                        return Err(Failure::Unavailable(fill(
                            &tr("{model} refused the API key, or the sign-in."),
                            &[("model", &model)],
                        )));
                    }
                    return Err(Failure::Unavailable(fill(
                        &tr("{model} answered with an error: {error}"),
                        &[("model", &model), ("error", &first(&detail, 200))],
                    )));
                }
                reply => {
                    if !local || Instant::now() > deadline {
                        self.cancelled()?;
                        let said = if reply.is_none() {
                            tr("Couldn't reach {model}.")
                        } else {
                            tr("{model} didn't start in time.")
                        };
                        return Err(Failure::Unavailable(fill(&said, &[("model", &name(&self.entry))])));
                    }
                }
            }
            if !told {
                on_status("starting");
                told = true;
            }
            std::thread::sleep(Duration::from_millis(500));
        }
    }

    /// Streams the answer: its text to on_text as it comes; returns the
    /// whole text and the tool calls. `options` go over the model's own,
    /// for this request.
    pub fn run(
        &self,
        messages: &[Value],
        tools: &Value,
        on_text: &mut dyn FnMut(&str),
        on_status: &mut dyn FnMut(&str),
        options: &Map<String, Value>,
    ) -> Result<(String, Vec<Call>), Failure> {
        let api = match text(&self.entry, "api") {
            "" => "chat",
            api => api,
        };
        let mut merged = self
            .entry
            .get("options")
            .and_then(Value::as_object)
            .cloned()
            .unwrap_or_default();
        merged.extend(options.clone());
        let (endpoint, mut body) = apis::build(api, messages, tools, &merged);
        if let Some(model) = self.entry.get("model").filter(|m| !m.is_null() && *m != "") {
            body.insert("model".into(), model.clone());
        }
        let mut reply = self.open(
            serde_json::to_string(&body).unwrap_or_default().as_bytes(),
            on_status,
            endpoint,
        )?;
        on_status("answering");
        let model = self
            .entry
            .get("name")
            .and_then(Value::as_str)
            .unwrap_or("The model")
            .to_string();
        let mut reading = Reader::new(api, &model, on_text);
        loop {
            let line = match reply.read_line() {
                Ok(Some(line)) => line,
                Ok(None) => break,
                Err(_) => {
                    self.cancelled()?;
                    return Err(Failure::Unavailable(fill(
                        &tr("The connection to {model} was lost."),
                        &[("model", &model)],
                    )));
                }
            };
            let line = String::from_utf8_lossy(&line);
            let Some(data) = line.trim().strip_prefix("data:") else {
                continue;
            };
            let data = data.trim();
            if data == "[DONE]" {
                break;
            }
            let Ok(chunk) = serde_json::from_str::<Value>(data) else {
                continue;
            };
            if reading.feed(&chunk)? {
                break;
            }
        }
        self.cancelled()?;
        reading.finish()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::system::tests::Environment;

    #[test]
    fn the_catalog_is_the_oses_then_the_persons() {
        let environment = Environment::new();
        let vendor = environment.folder.join("models.json");
        std::fs::write(
            &vendor,
            r#"[{"id": "a", "name": "A", "where": "local", "extra": "a"}, {"id": "b"}, {"name": "no id"}]"#,
        )
        .unwrap();
        environment.set("ASSISTANT_MODELS", &vendor);
        environment.set("XDG_CONFIG_HOME", environment.folder.join("config"));
        environment.set("EXTRAS_DIR", environment.folder.join("extras"));
        save_own(&[
            json!({"id": "b", "name": "Mine", "where": "online", "url": "https://example.org/v1", "own": true}),
            json!({"id": "c", "provider": "nobody"}),
        ]);
        let found = catalog();
        let ids: Vec<(&str, bool)> = found.iter().map(|e| (text(e, "id"), e["own"] == true)).collect();
        assert_eq!(ids, [("a", false), ("b", true)]);
        assert!(!ready(&found[0]) && ready(&found[1]));
        std::fs::create_dir_all(environment.folder.join("extras/a-vision")).unwrap();
        std::fs::write(environment.folder.join("extras/a-vision/mmproj.gguf"), "").unwrap();
        let shown = describe(&found[0]);
        assert_eq!(
            (shown["mark"].clone(), shown["sees"].clone(), shown["color"].clone()),
            (json!("A"), json!(true), json!("#6b6f80"))
        );
        assert!(
            !std::fs::read_to_string(environment.folder.join("config/assistant/models.json"))
                .unwrap()
                .contains("own")
        );
    }
}
