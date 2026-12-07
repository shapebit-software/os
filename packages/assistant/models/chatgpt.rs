// Sign in with ChatGPT: the person's ChatGPT plan answers for the assistant,
// as OpenAI documents it for open-source and local apps
// (https://developers.openai.com/siwc/token-sharing-open-source), written
// from those docs. No API key and no client secret: the first sign-in
// registers this installation, and OpenAI gives it a client id.
//
// The person signs in in their own browser, on OpenAI's page; the answer
// comes back to a listener on 127.0.0.1 (OAuth authorization code with
// PKCE). The tokens, with the client id, are in the keyring (providers.rs),
// never in a file or a log: the access token lasts an hour, and the refresh
// token, which changes with each refresh, 30 days. Signing out clears local
// tokens and attempts remote revocation, reporting when it could not be
// confirmed.
//
// Its identity check and PKCE challenge are built with the feature "online"
// alone: no provider is registered without it (providers.rs).

use std::io::{BufRead, BufReader, Write};
use std::net::TcpListener;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};

use crate::http::{self, Request, Target, Url, encode_query, parse_query};
use crate::providers;
use crate::system::{base64, config, env, fill, now, random, uuid};
use crate::translations::tr;

const RESOURCE: &str = "https://api.openai.com/v1";
const SCOPE: &str = "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct";
const NEEDED: &str = "chatgpt.tokens.use.direct";
const APP: &str = "ShapeBit OS";
// How long a sign-in waits for the person, and how long before the access
// token ends it is refreshed.
const WAIT: Duration = Duration::from_secs(600);
const EARLY: f64 = 120.0;
static LOCK: Mutex<()> = Mutex::new(());

fn auth() -> String {
    env("ASSISTANT_CHATGPT_AUTH").unwrap_or_else(|| "https://auth.openai.com".into())
}

/// This installation's id, kept from the first sign-in.
fn host_id() -> String {
    let path = config().join("assistant").join("host-id");
    if let Ok(kept) = std::fs::read_to_string(&path) {
        return kept.trim().to_string();
    }
    let made = format!("urn:uuid:{}", uuid());
    if let Some(parent) = path.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    let _ = std::fs::write(&path, format!("{made}\n"));
    made
}

fn record() -> Option<Map<String, Value>> {
    serde_json::from_str(&providers::secret("chatgpt")?).ok()
}

fn save(kept: &Map<String, Value>) -> Result<(), String> {
    providers::keep(
        "chatgpt",
        "Assistant: ChatGPT sign-in",
        &Value::Object(kept.clone()).to_string(),
    )
}

fn text(fields: &Map<String, Value>, key: &str) -> String {
    fields.get(key).and_then(Value::as_str).unwrap_or("").to_string()
}

/// {"email"} of the account signed in, or None.
pub fn account() -> Option<Value> {
    if !providers::providers().contains_key("chatgpt") {
        return None;
    }
    let kept = record()?;
    (!text(&kept, "refresh_token").is_empty()).then(|| json!({"email": text(&kept, "email")}))
}

fn unreachable_openai() -> String {
    tr("Couldn't reach OpenAI.")
}

/// A form posted to OpenAI's sign-in: its answer, with {"error"} for a
/// refusal.
fn post(path: &str, fields: &[(&str, &str)]) -> Result<Map<String, Value>, String> {
    let url = Url::parse(&format!("{}{path}", auth())).ok_or_else(unreachable_openai)?;
    let body = encode_query(fields);
    let request = Request::post(Target::Url(&url), body.as_bytes(), Duration::from_secs(30))
        .header("Content-Type", "application/x-www-form-urlencoded")
        .header("Accept", "application/json");
    let mut reply = http::send(request).map_err(|_| unreachable_openai())?;
    let data = reply.read(4_000_000).map_err(|_| unreachable_openai())?;
    if (200..300).contains(&reply.status) {
        if String::from_utf8_lossy(&data).trim().is_empty() {
            return Ok(Map::new());
        }
        return serde_json::from_slice(&data).map_err(|_| unreachable_openai());
    }
    let said: Option<Value> = serde_json::from_slice(&data).ok();
    let error = said
        .as_ref()
        .and_then(|s| s.get("error"))
        .cloned()
        .unwrap_or_else(|| json!(format!("http_{}", reply.status)));
    Ok(json!({"error": error}).as_object().unwrap().clone())
}

fn get_json(url: &str) -> Option<Value> {
    let url = Url::parse(url)?;
    let mut reply = http::send(Request::get(Target::Url(&url), Duration::from_secs(10))).ok()?;
    let data = reply.read(4_000_000).ok()?;
    (200..300)
        .contains(&reply.status)
        .then(|| serde_json::from_slice(&data).ok())
        .flatten()
}

/// Keys and revocation, discovered from the same issuer used for sign-in.
fn configuration() -> Result<Value, String> {
    let auth = auth();
    get_json(&format!("{auth}/.well-known/openid-configuration"))
        .filter(|found| found["issuer"] == auth.as_str())
        .ok_or_else(|| tr("Couldn't verify OpenAI's sign-in configuration."))
}

/// The person's identity, checked with the issuer's keys, not read unverified.
#[cfg(feature = "online")]
fn identity(token: &str, client_id: &str, nonce: &str) -> Result<Map<String, Value>, String> {
    use jsonwebtoken::{Algorithm, DecodingKey, Validation, decode, decode_header, jwk::JwkSet};
    let failed = || tr("OpenAI's sign-in identity couldn't be verified. Try signing in again.");
    let found = configuration().map_err(|_| failed())?;
    let keys: JwkSet = found["jwks_uri"]
        .as_str()
        .and_then(get_json)
        .and_then(|keys| serde_json::from_value(keys).ok())
        .ok_or_else(failed)?;
    let header = decode_header(token).map_err(|_| failed())?;
    if !matches!(header.alg, Algorithm::RS256 | Algorithm::ES256) {
        return Err(failed());
    }
    let key = header
        .kid
        .as_deref()
        .and_then(|kid| keys.find(kid))
        .ok_or_else(failed)?;
    let key = DecodingKey::from_jwk(key).map_err(|_| failed())?;
    let mut validation = Validation::new(header.alg);
    validation.leeway = 0;
    validation.set_audience(&[client_id]);
    validation.set_issuer(&[auth()]);
    validation.set_required_spec_claims(&["iss", "aud", "exp", "sub"]);
    let claims = decode::<Map<String, Value>>(token, &key, &validation)
        .map_err(|_| failed())?
        .claims;
    let same = |a: &[u8], b: &[u8]| a.len() == b.len() && a.iter().zip(b).fold(0, |d, (x, y)| d | (x ^ y)) == 0;
    if !claims
        .get("nonce")
        .and_then(Value::as_str)
        .is_some_and(|n| same(n.as_bytes(), nonce.as_bytes()))
    {
        return Err(failed());
    }
    if claims.get("sub").and_then(Value::as_str).is_none_or(str::is_empty) {
        return Err(failed());
    }
    Ok(claims)
}

#[cfg(not(feature = "online"))]
fn identity(_: &str, _: &str, _: &str) -> Result<Map<String, Value>, String> {
    Err(tr("This provider is not supported."))
}

/// The PKCE challenge of a verifier: its SHA-256, in base64 for URLs.
#[cfg(feature = "online")]
fn challenge(verifier: &str) -> String {
    base64(
        ring::digest::digest(&ring::digest::SHA256, verifier.as_bytes()).as_ref(),
        true,
    )
}

#[cfg(not(feature = "online"))]
fn challenge(_: &str) -> String {
    String::new()
}

fn escaped(text: &str) -> String {
    text.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#x27;")
}

/// What is told when a sign-in ends: the error for people, or None.
pub type Done = Box<dyn Fn(&str, Option<String>) + Send + Sync>;

struct Inner {
    state: String,
    verifier: String,
    nonce: String,
    client_id: Option<String>,
    subject: Option<String>,
    redirect: String,
    ended: AtomicBool,
    shutdown: AtomicBool,
    done: Done,
}

/// One sign-in: url is the page to open; done(state, error or None) is
/// called when it ends.
pub struct SignIn {
    pub url: String,
    pub state: String,
    inner: Arc<Inner>,
}

impl SignIn {
    pub fn new(done: Done) -> Result<SignIn, String> {
        let kept = record().unwrap_or_default();
        let client_id = Some(text(&kept, "client_id")).filter(|c| !c.is_empty());
        // Only the port may change between sign-ins: the host and path stay.
        let listener = TcpListener::bind("127.0.0.1:0").map_err(|e| e.to_string())?;
        let port = listener.local_addr().map_err(|e| e.to_string())?.port();
        let inner = Arc::new(Inner {
            state: base64(&random(24), true),
            verifier: base64(&random(48), true),
            nonce: base64(&random(24), true),
            subject: Some(text(&kept, "subject")).filter(|s| !s.is_empty()),
            client_id: client_id.clone(),
            redirect: format!("http://127.0.0.1:{port}/auth/callback"),
            ended: AtomicBool::new(false),
            shutdown: AtomicBool::new(false),
            done,
        });
        let host = host_id();
        let challenge = challenge(&inner.verifier);
        let mut query = vec![
            ("client_id", client_id.as_deref().unwrap_or("dynamic_agent_client")),
            ("ext_agent_host_id", &host),
            ("response_type", "code"),
            ("redirect_uri", &inner.redirect),
            ("scope", SCOPE),
            ("resource", RESOURCE),
            ("state", &inner.state),
            ("nonce", &inner.nonce),
            ("code_challenge_method", "S256"),
            ("code_challenge", &challenge),
        ];
        let hint = text(&kept, "id_token");
        if client_id.is_none() {
            query.push(("agent_name_hint", APP));
        } else if !hint.is_empty() {
            query.push(("id_token_hint", &hint));
        }
        let url = format!("{}/api/accounts/authorize?{}", auth(), encode_query(&query));
        let serving = inner.clone();
        std::thread::spawn(move || serve(listener, serving));
        Ok(SignIn {
            url,
            state: inner.state.clone(),
            inner,
        })
    }

    pub fn cancel(&self) {
        self.inner.shutdown.store(true, Ordering::SeqCst);
    }
}

fn serve(listener: TcpListener, inner: Arc<Inner>) {
    let _ = listener.set_nonblocking(true);
    let deadline = Instant::now() + WAIT;
    while !inner.shutdown.load(Ordering::SeqCst) && Instant::now() < deadline {
        match listener.accept() {
            Ok((stream, _)) => answer(stream, &inner),
            Err(_) => std::thread::sleep(Duration::from_millis(50)),
        }
    }
    if !inner.ended.load(Ordering::SeqCst) {
        end(&inner, Some(tr("The sign-in took too long, or was cancelled.")));
    }
}

/// The browser's request, answered.
fn answer(mut stream: std::net::TcpStream, inner: &Inner) {
    let _ = stream.set_nonblocking(false);
    let _ = stream.set_read_timeout(Some(Duration::from_secs(10)));
    let mut reader = BufReader::new(match stream.try_clone() {
        Ok(s) => s,
        Err(_) => return,
    });
    let mut line = String::new();
    let _ = reader.read_line(&mut line);
    loop {
        let mut header = String::new();
        if reader.read_line(&mut header).unwrap_or(0) == 0 || header.trim().is_empty() {
            break;
        }
    }
    let target = line.split_whitespace().nth(1).unwrap_or("/");
    let (path, query) = target.split_once('?').unwrap_or((target, ""));
    if path != "/auth/callback" {
        let _ = stream.write_all(b"HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
        return;
    }
    let error = callback(inner, &parse_query(query));
    let page = match &error {
        None => tr("Signed in. You can close this page and go back to ShapeBit."),
        Some(error) => fill(
            &tr("Not signed in: {error} You can close this page."),
            &[("error", &escaped(error))],
        ),
    };
    let body =
        format!("<!doctype html><meta charset=utf-8><title>ShapeBit</title><p style='font:16px sans-serif'>{page}</p>");
    let head = format!(
        "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {}\r\nConnection: close\r\n\r\n",
        body.len()
    );
    let _ = stream.write_all(head.as_bytes());
    let _ = stream.write_all(body.as_bytes());
    inner.shutdown.store(true, Ordering::SeqCst);
}

fn end(inner: &Inner, error: Option<String>) {
    inner.ended.store(true, Ordering::SeqCst);
    (inner.done)(&inner.state, error);
}

/// The browser's return: the error for people, or None.
fn callback(inner: &Inner, query: &[(String, String)]) -> Option<String> {
    let field = |name: &str| {
        query
            .iter()
            .find(|(k, _)| k == name)
            .map(|(_, v)| v.as_str())
            .unwrap_or("")
    };
    if field("state") != inner.state {
        return Some(tr("The answer didn't belong to this sign-in."));
    }
    if inner.ended.load(Ordering::SeqCst) {
        return None;
    }
    if !field("error").is_empty() {
        let error = if field("error") == "access_denied" {
            tr("You declined.")
        } else {
            fill(&tr("OpenAI answered {error}."), &[("error", field("error"))])
        };
        end(inner, Some(error.clone()));
        return Some(error);
    }
    let issued = Some(field("client_id").to_string())
        .filter(|c| !c.is_empty())
        .or(inner.client_id.clone());
    let Some(issued) = issued.filter(|i| inner.client_id.as_ref().is_none_or(|c| c == i)) else {
        let error = "OpenAI gave no client id.".to_string();
        end(inner, Some(error.clone()));
        return Some(error);
    };
    let signed = || -> Result<(), String> {
        let tokens = post(
            "/api/accounts/oauth/token",
            &[
                ("grant_type", "authorization_code"),
                ("client_id", &issued),
                ("code", field("code")),
                ("code_verifier", &inner.verifier),
                ("redirect_uri", &inner.redirect),
                ("resource", RESOURCE),
            ],
        )?;
        if !tokens.contains_key("access_token") {
            let error = tokens.get("error").map_or("no token".into(), |e| {
                e.as_str().map_or_else(|| e.to_string(), str::to_string)
            });
            return Err(fill(&tr("OpenAI didn't sign you in ({error})."), &[("error", &error)]));
        }
        let user = identity(&text(&tokens, "id_token"), &issued, &inner.nonce)?;
        let subject = text(&user, "sub");
        if inner.subject.as_ref().is_some_and(|s| *s != subject) {
            return Err(tr(
                "This installation is registered to a different OpenAI account. Sign in with the original account.",
            ));
        }
        if !text(&tokens, "scope").split_whitespace().any(|s| s == NEEDED) {
            return Err(tr(
                "Using your ChatGPT plan here wasn't allowed. Your plan may not include it.",
            ));
        }
        let _held = LOCK.lock().unwrap_or_else(|e| e.into_inner());
        let kept = json!({"client_id": issued, "subject": subject, "email": text(&user, "email"),
                          "id_token": tokens["id_token"], "access_token": tokens["access_token"],
                          "refresh_token": text(&tokens, "refresh_token"), "expires_at": now() + lasts(&tokens),
                          "scope": text(&tokens, "scope")});
        save(kept.as_object().unwrap())
    };
    match signed() {
        Ok(()) => {
            end(inner, None);
            None
        }
        Err(error) => {
            end(inner, Some(error.clone()));
            Some(error)
        }
    }
}

/// How long, in seconds, a token lasts.
fn lasts(tokens: &Map<String, Value>) -> f64 {
    match tokens.get("expires_in") {
        Some(Value::Number(n)) => n.as_f64().unwrap_or(3600.0),
        Some(Value::String(s)) => s.parse().unwrap_or(3600.0),
        _ => 3600.0,
    }
}

/// What is kept of a sign-in that ended: the client id, and whose it is.
fn kept_after(kept: &Map<String, Value>, email: bool) -> Map<String, Value> {
    let mut left = Map::new();
    left.insert(
        "client_id".into(),
        kept.get("client_id").cloned().unwrap_or(Value::Null),
    );
    if email {
        left.insert("email".into(), json!(text(kept, "email")));
    }
    if !text(kept, "subject").is_empty() {
        left.insert("subject".into(), kept["subject"].clone());
    }
    left
}

/// A valid access token, refreshed if it is about to end; or why the person
/// must sign in again.
pub fn access_token() -> Result<String, String> {
    let _held = LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let Some(mut kept) = record().filter(|k| !text(k, "refresh_token").is_empty()) else {
        return Err(tr("Sign in to ChatGPT in Settings > Assistant > Models."));
    };
    if kept.get("expires_at").and_then(Value::as_f64).unwrap_or(0.0) - EARLY > now() {
        return Ok(text(&kept, "access_token"));
    }
    let tokens = post(
        "/api/accounts/oauth/token",
        &[
            ("grant_type", "refresh_token"),
            ("client_id", &text(&kept, "client_id")),
            ("refresh_token", &text(&kept, "refresh_token")),
            ("resource", RESOURCE),
        ],
    )?;
    if !tokens.contains_key("access_token") {
        if tokens.get("error") == Some(&json!("invalid_client")) {
            return Err(tr(
                "OpenAI no longer knows this installation; sign in to ChatGPT again.",
            ));
        }
        // The refresh token is used up, ended, or taken back: only signing in again helps.
        save(&kept_after(&kept, true))?;
        return Err(tr(
            "The ChatGPT sign-in ended; sign in again in Settings > Assistant > Models.",
        ));
    }
    let refresh = Some(text(&tokens, "refresh_token"))
        .filter(|r| !r.is_empty())
        .unwrap_or_else(|| text(&kept, "refresh_token"));
    kept.insert("access_token".into(), tokens["access_token"].clone());
    kept.insert("refresh_token".into(), json!(refresh));
    kept.insert("expires_at".into(), json!(now() + lasts(&tokens)));
    save(&kept)?;
    Ok(text(&kept, "access_token"))
}

/// Revokes the sign-in at OpenAI, then forgets it here; the client id stays,
/// for the next sign-in. A warning if the revocation wasn't confirmed.
pub fn sign_out() -> Option<String> {
    let _held = LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let kept = record()?;
    let mut warning = None;
    if !text(&kept, "refresh_token").is_empty() {
        let revoke = || -> Result<(), String> {
            let endpoint = configuration()?
                .get("revocation_endpoint")
                .and_then(Value::as_str)
                .map(str::to_string)
                .ok_or_else(|| tr("Unexpected revocation endpoint."))?;
            let auth = auth();
            // Reject an unexpected origin before sending a refresh token.
            if !endpoint.starts_with(&format!("{auth}/")) {
                return Err(tr("Unexpected revocation endpoint."));
            }
            let fields = [
                ("token", text(&kept, "refresh_token")),
                ("token_type_hint", "refresh_token".into()),
                ("client_id", text(&kept, "client_id")),
            ];
            let fields: Vec<(&str, &str)> = fields.iter().map(|(k, v)| (*k, v.as_str())).collect();
            if post(&endpoint[auth.len()..], &fields)?.contains_key("error") {
                return Err(tr("Revocation was refused."));
            }
            Ok(())
        };
        for attempt in 0..2 {
            if revoke().is_ok() {
                break;
            }
            if attempt == 0 {
                std::thread::sleep(Duration::from_millis(200));
            } else {
                warning = Some(tr(
                    "Signed out on this computer. Remote revocation wasn't confirmed; disconnect ShapeBit in ChatGPT Settings.",
                ));
            }
        }
    }
    let _ = save(&kept_after(&kept, false));
    warning
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn errors_are_escaped_for_the_page() {
        assert_eq!(escaped("couldn't <b>"), "couldn&#x27;t &lt;b&gt;");
    }

    #[cfg(feature = "online")]
    #[test]
    fn the_challenge_is_the_verifiers_sha256() {
        // RFC 7636, appendix B.
        assert_eq!(
            challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
            "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM"
        );
    }
}
