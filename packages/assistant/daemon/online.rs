// Online models: what the shell asks of providers and of ChatGPT's sign-in
// (models/providers.rs, models/chatgpt.rs).

use std::sync::Arc;

use serde_json::{Map, Value, json};

use crate::assistant::{Assistant, State, event, string};
use crate::chatgpt::{self, SignIn};
use crate::models;
use crate::providers;
use crate::system::first;
use crate::translations::tr;

impl Assistant {
    /// The models a provider offers, told to the shell when it answers.
    pub(crate) fn provider_models(self: &Arc<Self>, request: &Map<String, Value>) -> Option<Value> {
        let field = |name: &str| request.get(name);
        let provider = string(field("provider"));
        if !providers::providers().contains_key(&provider) {
            return Some(event(
                "provider-models",
                json!({"provider": field("provider"), "error": tr("This provider is not supported.")}),
            ));
        }
        let key = field("key").and_then(Value::as_str).unwrap_or("").to_string();
        self.later(move |me| me.list_provider(&provider, &key));
        None
    }

    /// Start signing in to ChatGPT, or sign out.
    pub(crate) fn chatgpt(self: &Arc<Self>, s: &mut State, op: &str) -> Option<Value> {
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
        Some(
            match SignIn::new(Box::new(move |state, error| me.signed_in(state, error))) {
                Ok(signin) => {
                    let url = signin.url.clone();
                    s.signin = Some(signin);
                    event("chatgpt", json!({"url": url}))
                }
                Err(error) => event("chatgpt", json!({"error": error})),
            },
        )
    }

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

    pub(crate) fn add_model(self: &Arc<Self>, s: &mut State, request: &Map<String, Value>) -> Value {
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

    pub(crate) fn remove_model(self: &Arc<Self>, s: &mut State, id: &str) {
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
}
