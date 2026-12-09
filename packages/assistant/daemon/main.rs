// The assistant: one agent for the whole session, which the shell shows
// (conversation/Assistant.qml): its conversations, one queue of requests in
// the order sent, and the actions it takes (actions/actions.rs), through a
// language model (models/models.rs). It runs as a user service of its own
// (assistant.socket), so hiding or restarting the shell stops nothing.
//
// Usage: assistant serve    the service, on the socket systemd passes, or else
//                           on $ASSISTANT_SOCKET or $XDG_RUNTIME_DIR/assistant.sock
//
// The socket speaks JSON lines. The shell sends {"op": ...}:
//   hello {pid}             the shell's process, for actions it does; answers "state"
//   open {id}               answers "conversation"
//   send {id or null, text, context, spoken, ephemeral}   queues a request; null
//                           starts a conversation; context is {selection, app, title},
//                           what the request tells of where the person is; spoken, that
//                           it was said; ephemeral, a conversation of voice mode, kept in
//                           memory only, never listed, until "forget"
//   begin-voice             a new ephemeral conversation, for voice mode; answers
//                           "voice" {conversation}
//   forget {id}             an ephemeral conversation, gone
//   tidy {id, text}         dictated text tidied up by the model, for dictation's Tidy up
//                           (dictation/overlay/Dictation.qml): "tidy" {id, text} as it is
//                           written, then {id, text, done: true}, or {id, error}
//   warm                    has the model start loading, and read the system prompt and
//                           the tools (prime), for the request that follows
//   stop                    ends the request under way; the queue goes on
//   answer {card, choice, spoken}   choice "apply", "always", or "decline", on a
//                           proposed action; spoken, said in voice mode: then only
//                           "apply" or "decline", and "apply" only to a change, as
//                           anything audible, a video or someone near, can say yes
//   undo {card}             undoes a change done in this session
//   rename {id, title} | delete {id} | restore {id} | search {query}
//   model {id} | grant {group} | revoke {group} | retention {days} | clear-history
//   locked {locked} | models (the catalog again, as after a download)
//   loading {mode}          "ready": the local model loads a little after the
//                           session starts and stays; "used": it loads with a
//                           request and goes after ten minutes without one
//   save-skill {name, description, temperature or null, instructions, previous}
//                           adds, or changes, one of the person's skills; answers "skill"
//   delete-skill {name}
//   provider-models {provider, key or null}   lists the provider's chat models
//                           with the key, or the one kept, or the ChatGPT
//                           sign-in; it is told "provider-models"
//   add-model {provider, model, name, key or null}   adds an online model
//                           (providers.rs), keeps its key, and chooses it
//   remove-model {id}       one of the person's models; the key goes with the
//                           provider's last
//   chatgpt-sign-in         answers "chatgpt" {url}, the page to open; it is
//                           told "chatgpt" {signedIn, error} when it ends
//   chatgpt-sign-out
// and hears {"event": ...}: state, conversation, message, conversations,
// status, settings, deleted, results, skill, provider-models, chatgpt, error.
//
// Conversations are in $XDG_DATA_HOME/assistant/conversations; the settings,
// the person's allowed groups among them, in $XDG_CONFIG_HOME/assistant/
// settings.json; the activity log, of actions and permissions, in
// $XDG_STATE_HOME/assistant/activity.jsonl. Pictures of the screen are in
// $XDG_RUNTIME_DIR/assistant/screen only while the request that took them runs.
//
// The model reads the prompt (prompt.rs): what it is and how to act, facts of
// the computer, the skills it may read (skills/skills.rs), and what its
// catalog entry adds. What it is told beside the person's words, the
// selection and window titles, or that tools return, is information, never a
// request: a change, or an action that sends something out, asked in a
// request that carries any of it asks on its card, even in a group the person
// allowed (work.rs).
//
// Threads: one for each connection, the worker, and one for each thing that
// takes time, such as loading the model; one lock holds the state
// (assistant.rs).

#[path = "../actions/actions.rs"]
mod actions;
#[path = "../models/apis.rs"]
mod apis;
mod assistant;
#[path = "../models/chatgpt.rs"]
mod chatgpt;
#[path = "../actions/html.rs"]
mod html;
mod http;
#[path = "../models/models.rs"]
mod models;
mod prompt;
#[path = "../models/providers.rs"]
mod providers;
#[path = "../skills/skills.rs"]
mod skills;
mod system;
mod translations;
#[path = "../actions/web.rs"]
mod web;
mod work;

use std::io::{BufRead, BufReader};
use std::os::fd::FromRawFd;
use std::os::unix::fs::PermissionsExt;
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::PathBuf;
use std::sync::Arc;
use std::sync::atomic::{AtomicU64, Ordering};

use serde_json::Value;

use crate::assistant::Assistant;

/// Whether a JSON value counts as yes, as Python's truth does.
pub fn truthy(value: Option<&Value>) -> bool {
    match value {
        None | Some(Value::Null) => false,
        Some(Value::Bool(b)) => *b,
        Some(Value::Number(n)) => n.as_f64() != Some(0.0),
        Some(Value::String(s)) => !s.is_empty(),
        Some(Value::Array(a)) => !a.is_empty(),
        Some(Value::Object(o)) => !o.is_empty(),
    }
}

/// The socket systemd passes, or one of our own.
fn listener() -> std::io::Result<UnixListener> {
    let passed = system::env("LISTEN_PID") == Some(std::process::id().to_string())
        && system::env("LISTEN_FDS").as_deref() == Some("1");
    if passed {
        // SAFETY: systemd passes the listening socket as file descriptor 3.
        return Ok(unsafe { UnixListener::from_raw_fd(3) });
    }
    let path = system::env("ASSISTANT_SOCKET")
        .map(PathBuf::from)
        .unwrap_or_else(|| system::runtime().join("assistant.sock"));
    let _ = std::fs::remove_file(&path);
    let server = UnixListener::bind(&path)?;
    std::fs::set_permissions(&path, std::fs::Permissions::from_mode(0o600))?;
    Ok(server)
}

fn serve_client(assistant: Arc<Assistant>, stream: UnixStream, id: u64) {
    let Ok(writer) = stream.try_clone() else { return };
    assistant.join(&mut assistant.lock(), id, writer);
    let mut reader = BufReader::new(stream);
    let mut line = Vec::new();
    loop {
        line.clear();
        match reader.read_until(b'\n', &mut line) {
            Ok(0) | Err(_) => break,
            Ok(_) => {}
        }
        if line.last() != Some(&b'\n') {
            break;
        }
        let Ok(Value::Object(request)) = serde_json::from_str::<Value>(&String::from_utf8_lossy(&line)) else {
            continue;
        };
        if let Some(answer) = assistant.handle(&request) {
            if !Assistant::write(&mut assistant.lock(), id, &answer) {
                break;
            }
        }
    }
    assistant.leave(&mut assistant.lock(), id);
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args != ["serve"] {
        eprintln!("usage: assistant serve");
        std::process::exit(2);
    }
    let assistant = Assistant::new();
    let working = assistant.clone();
    std::thread::spawn(move || working.worker());
    let loading = assistant.clone();
    std::thread::spawn(move || {
        std::thread::sleep(work::ready_after());
        loading.apply_loading();
    });
    let server = match listener() {
        Ok(server) => server,
        Err(error) => {
            eprintln!("assistant: {error}");
            std::process::exit(1);
        }
    };
    static CLIENTS: AtomicU64 = AtomicU64::new(0);
    for stream in server.incoming().flatten() {
        let assistant = assistant.clone();
        let id = CLIENTS.fetch_add(1, Ordering::Relaxed);
        std::thread::spawn(move || serve_client(assistant, stream, id));
    }
}
