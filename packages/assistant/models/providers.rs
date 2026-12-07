// The online providers a person adds models from, in Settings > Assistant >
// Models: how each is reached, how its models are listed, and where its
// credentials are kept. models.rs streams answers through them.
//
// No online providers are registered in the shipped system. ChatGPT sign-in
// (chatgpt.rs) and generic API-key storage, discovery and protocols remain
// for future integrations: built with the feature "online", the providers
// in $ASSISTANT_TEST_PROVIDERS are registered, for the tests alone
// (daemon/test_assistant_online.py): {id: its definition, or true for
// ChatGPT's}.
//
// Keys and ChatGPT's tokens are in the keyring (secret-tool), never in a
// file: attribute assistant-provider, the provider's id.

use std::sync::OnceLock;
use std::time::Duration;

use serde_json::{Map, Value, json};

use crate::http::{self, Request, Target, Url};
use crate::system::{self, env, fill};
use crate::translations::tr;

pub const ANTHROPIC_VERSION: &str = "2023-06-01";
// Of a provider's models, those that are not for chat.
const NOT_CHAT: [&str; 18] = [
    "embed",
    "tts",
    "whisper",
    "audio",
    "realtime",
    "transcribe",
    "image",
    "dall-e",
    "moderation",
    "search",
    "imagen",
    "veo",
    "live",
    "aqa",
    "babbage",
    "davinci",
    "computer-use",
    "codex",
];

/// ChatGPT's definition: its name, how the person signs in ("plan" or
/// "key"), the API it speaks, its base, the mark and color its models show
/// with, and where its usage is managed. Retained for a future integration;
/// registering it requires an explicit code change.
#[cfg_attr(not(feature = "online"), allow(dead_code))]
fn chatgpt() -> Value {
    let url = env("ASSISTANT_CHATGPT_URL").unwrap_or_else(|| "https://api.openai.com/v1".into());
    json!({"name": "ChatGPT", "auth": "plan", "api": "responses", "url": url, "mark": "C", "color": "#10a37f",
           "usage": "https://chatgpt.com/settings/usage"})
}

/// The providers registered: none in the shipped system.
pub fn providers() -> &'static Map<String, Value> {
    static FOUND: OnceLock<Map<String, Value>> = OnceLock::new();
    FOUND.get_or_init(|| {
        #[cfg(feature = "online")]
        {
            let listed: Map<String, Value> = env("ASSISTANT_TEST_PROVIDERS")
                .and_then(|text| serde_json::from_str(&text).ok())
                .unwrap_or_default();
            listed
                .into_iter()
                .map(|(id, definition)| {
                    (
                        id,
                        if definition == json!(true) {
                            chatgpt()
                        } else {
                            definition
                        },
                    )
                })
                .collect()
        }
        #[cfg(not(feature = "online"))]
        Map::new()
    })
}

fn field<'a>(provider: &str, name: &str) -> &'a str {
    providers()
        .get(provider)
        .and_then(|p| p.get(name))
        .and_then(Value::as_str)
        .unwrap_or("")
}

// The keyring.

pub fn secret(provider: &str) -> Option<String> {
    let found = system::run(
        &["secret-tool", "lookup", "assistant-provider", provider],
        None,
        Duration::from_secs(10),
    )
    .ok()?;
    let value = found.stdout.trim();
    (found.success && !value.is_empty()).then(|| value.to_string())
}

pub fn keep(provider: &str, label: &str, value: &str) -> Result<(), String> {
    let failed = |reason: &str| fill(&tr("The keyring couldn't keep it: {error}."), &[("error", reason)]);
    let command = [
        "secret-tool",
        "store",
        &format!("--label={label}"),
        "assistant-provider",
        provider,
    ];
    match system::run(&command, Some(value), Duration::from_secs(10)) {
        Ok(done) if done.success => Ok(()),
        Ok(done) => Err(failed(
            done.stderr.trim().lines().last().unwrap_or("no keyring answered"),
        )),
        Err(system::RunError::Late) => Err(failed("it didn't answer in time")),
        Err(system::RunError::Missing) => Err(failed("secret-tool is missing")),
        Err(system::RunError::Other(error)) => Err(failed(&error.to_string())),
    }
}

pub fn forget(provider: &str) {
    system::quietly(
        &["secret-tool", "clear", "assistant-provider", provider],
        Duration::from_secs(10),
    );
}

pub fn keep_key(provider: &str, key: &str) -> Result<(), String> {
    keep(
        provider,
        &format!("Assistant: {} API key", field(provider, "name")),
        key.trim(),
    )
}

/// A valid ChatGPT access token, or why the person must sign in again.
pub fn chatgpt_token() -> Result<String, String> {
    crate::chatgpt::access_token()
}

// Asking a provider.

fn get(url: &str, headers: Vec<(&str, String)>) -> Result<Value, String> {
    let reach = |error: &dyn std::fmt::Display| {
        fill(
            &tr("Couldn't reach the provider: {error}."),
            &[("error", &error.to_string())],
        )
    };
    let parsed = Url::parse(url).ok_or_else(|| reach(&"no such address"))?;
    let mut request = Request::get(Target::Url(&parsed), Duration::from_secs(30)).header("Accept", "application/json");
    request.headers.extend(headers);
    let mut reply = http::send(request).map_err(|e| reach(&e))?;
    let body = reply.read(4_000_000).map_err(|e| reach(&e))?;
    if reply.status == 401 || reply.status == 403 {
        return Err(tr("The provider refused the key, or the sign-in."));
    }
    if reply.status != 200 {
        return Err(fill(
            &tr("The provider answered {status}."),
            &[("status", &reply.status.to_string())],
        ));
    }
    serde_json::from_slice(&body).map_err(|_| tr("The provider's answer couldn't be read."))
}

/// The chat models the credential may use, as the provider lists them:
/// [{"model", "name"}].
pub fn list_models(provider: &str, credential: &str) -> Result<Vec<Value>, String> {
    let headers = if field(provider, "api") == "anthropic" {
        vec![
            ("x-api-key", credential.to_string()),
            ("anthropic-version", ANTHROPIC_VERSION.to_string()),
        ]
    } else {
        vec![("Authorization", format!("Bearer {credential}"))]
    };
    let found = get(&format!("{}/models", field(provider, "url")), headers)?;
    let name = |m: &Value, model: &str| {
        json!(
            m.get("display_name")
                .and_then(Value::as_str)
                .filter(|n| !n.is_empty())
                .unwrap_or(model)
        )
    };
    let listed = |key: &str| found.get(key).and_then(Value::as_array).cloned().unwrap_or_default();
    if provider == "chatgpt" {
        // Sign in with ChatGPT lists {"models": [{slug, display_name, visibility}]}, in the order to keep.
        return Ok(listed("models")
            .iter()
            .filter(|m| m["visibility"] == "list")
            .map(|m| {
                let model = m["slug"].as_str().unwrap_or("");
                json!({"model": model, "name": name(m, model)})
            })
            .collect());
    }
    let mut models: Vec<Value> = listed("data")
        .iter()
        .filter_map(|m| {
            let id = m.get("id").and_then(Value::as_str).unwrap_or("");
            let model = id.strip_prefix("models/").unwrap_or(id);
            let chat = !model.is_empty() && !NOT_CHAT.iter().any(|word| model.contains(word));
            chat.then(|| json!({"model": model, "name": name(m, model)}))
        })
        .collect();
    if field(provider, "api") != "anthropic" {
        // Newest, by name, first: the providers list in no useful order.
        models.sort_by(|a, b| b["model"].as_str().cmp(&a["model"].as_str()));
    }
    Ok(models)
}

/// A model's catalog entry (models.rs).
pub fn entry(provider: &str, model: &str, name: &str) -> Value {
    json!({"id": format!("{provider}:{model}"), "name": if name.is_empty() { model } else { name },
           "mark": field(provider, "mark"), "color": field(provider, "color"), "where": "online",
           "provider": provider, "api": field(provider, "api"), "url": field(provider, "url"), "model": model,
           "vision": true})
}

/// What the shell shows of the providers.
pub fn describe() -> Value {
    let shown: Map<String, Value> = providers()
        .iter()
        .map(|(id, p)| {
            (
                id.clone(),
                json!({"name": p.get("name"), "auth": p.get("auth"), "usage": p.get("usage")}),
            )
        })
        .collect();
    Value::Object(shown)
}
