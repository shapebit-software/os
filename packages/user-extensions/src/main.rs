//! extension-host: runs the person's own extensions apart from the shell,
//! and is all the shell hears of them (README.md). It starts each one that is
//! on, and was given what it asks for, in its sandbox (sandbox.rs); checks
//! what it says (protocol.rs) and gives the shell its state at most ten times
//! a second; passes it what the person did; restarts it after 1, 5, then 30
//! seconds; and turns it off after 5 failures in 10 minutes. What goes wrong
//! goes to the journal, each line with the extension's id.

mod manifest;
mod protocol;
mod sandbox;
mod settings;

use manifest::Manifest;
use protocol::{Message, Places, State};
use serde_json::{Value, json};
use std::collections::BTreeMap;
use std::env;
use std::io::{BufRead, BufReader, Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::{Arc, Mutex, MutexGuard};
use std::thread;
use std::time::{Duration, Instant};

/// How long it waits before starting one again, by how often it failed.
const BACKOFF: [u64; 3] = [1, 5, 30];
/// Failures in a while that turn an extension off.
const FAILURES: usize = 5;
const FAILURES_WITHIN: Duration = Duration::from_secs(600);
/// How long one has to say hello.
const HELLO_WITHIN: Duration = Duration::from_secs(10);
/// Notifications in a minute.
const NOTIFICATIONS: usize = 5;
const TICK: Duration = Duration::from_millis(100);

/// Where things are, from the session's environment.
struct Paths {
    extensions: PathBuf,
    data: PathBuf,
    settings: PathBuf,
    socket: PathBuf,
    home: PathBuf,
    runtime: PathBuf,
    wayland: String,
    lang: String,
    /// The person's language, when it differs from LANG's (environment.d).
    messages: String,
    language: String,
    /// Whether extensions run in their sandbox; only tests run them bare.
    sandboxed: bool,
    /// The host's own unit, which their scopes are bound to, when systemd
    /// runs it.
    unit: Option<String>,
    /// How much shorter its waits are: 1, or 100 in tests
    /// (EXTENSION_HOST_FAST), which would otherwise wait a minute.
    hurry: u32,
}

impl Paths {
    fn from_env() -> Paths {
        let var = |name: &str| env::var(name).ok().filter(|v| !v.is_empty());
        let home = PathBuf::from(var("HOME").unwrap_or_else(|| "/".into()));
        let data_home = var("XDG_DATA_HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| home.join(".local/share"));
        let config_home = var("XDG_CONFIG_HOME")
            .map(PathBuf::from)
            .unwrap_or_else(|| home.join(".config"));
        let runtime = PathBuf::from(var("XDG_RUNTIME_DIR").unwrap_or_else(|| "/tmp".into()));
        let wayland = var("WAYLAND_DISPLAY").unwrap_or_else(|| "wayland-0".into());
        Paths {
            extensions: var("EXTENSIONS_DIR")
                .map(PathBuf::from)
                .unwrap_or_else(|| data_home.join("shapebit/extensions")),
            data: data_home.join("shapebit/extension-data"),
            settings: config_home.join("shapebit/extensions.json"),
            socket: var("EXTENSIONS_SOCKET")
                .map(PathBuf::from)
                .unwrap_or_else(|| runtime.join(format!("shapebit/extensions-{wayland}.sock"))),
            home,
            runtime,
            wayland,
            lang: var("LANG").unwrap_or_else(|| "C.UTF-8".into()),
            messages: var("LC_MESSAGES").unwrap_or_default(),
            language: var("LANGUAGE").unwrap_or_default(),
            sandboxed: var("EXTENSION_SANDBOX").as_deref() != Some("none"),
            unit: var("INVOCATION_ID").map(|_| "shapebit-extension-host.service".into()),
            hurry: if var("EXTENSION_HOST_FAST").is_some() { 100 } else { 1 },
        }
    }
}

struct Running {
    process: Child,
    stdin: ChildStdin,
    started: Instant,
    hello: bool,
}

struct Extension {
    manifest: Manifest,
    state: State,
    dirty: bool,
    running: Option<Running>,
    /// Which start the running one is, so that what an earlier one said or
    /// did after it stopped is ignored.
    generation: u64,
    failures: Vec<Instant>,
    next_start: Instant,
    notified: Vec<Instant>,
}

struct Host {
    paths: Paths,
    extensions: BTreeMap<String, Extension>,
    shell: Option<UnixStream>,
    /// What the shell was last told of every extension there is.
    catalog_sent: Value,
    generation: u64,
}

fn log(id: &str, what: &str) {
    eprintln!("{id}: {what}");
}

fn lock(host: &Mutex<Host>) -> MutexGuard<'_, Host> {
    host.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

impl Host {
    fn send(&mut self, line: &Value) {
        if let Some(shell) = self.shell.as_mut() {
            if shell.write_all(format!("{line}\n").as_bytes()).is_err() {
                self.shell = None;
            }
        }
    }

    /// Starts an extension; one that cannot start counts as failing.
    fn start(host: &Arc<Mutex<Host>>, me: &mut Host, id: &str) {
        let paths = &me.paths;
        let Some(extension) = me.extensions.get(id) else { return };
        let data = paths.data.join(id);
        for folder in [data.clone(), data.join("config"), data.join("cache")] {
            let _ = std::fs::create_dir_all(folder);
        }
        let command = if paths.sandboxed {
            let session = sandbox::Session {
                home: &paths.home,
                runtime: &paths.runtime,
                wayland: &paths.wayland,
                lang: &paths.lang,
                messages: &paths.messages,
                language: &paths.language,
            };
            sandbox::command(&extension.manifest, &data, &session, paths.unit.as_deref())
        } else {
            vec![extension.manifest.exec.display().to_string()]
        };
        let spawned = Command::new(&command[0])
            .args(&command[1..])
            .current_dir(&extension.manifest.folder)
            .env("HOME", &data)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn();
        me.generation += 1;
        let generation = me.generation;
        let extension = me.extensions.get_mut(id).expect("there");
        match spawned {
            Ok(mut process) => {
                let (stdout, stderr, stdin) = (process.stdout.take(), process.stderr.take(), process.stdin.take());
                extension.generation = generation;
                extension.running = Some(Running {
                    process,
                    stdin: stdin.expect("piped"),
                    started: Instant::now(),
                    hello: false,
                });
                log(id, &format!("started {}", extension.manifest.version));
                let (host, owner) = (Arc::clone(host), id.to_string());
                thread::spawn(move || read_extension(host, owner, generation, stdout.expect("piped")));
                let owner = id.to_string();
                thread::spawn(move || {
                    for line in BufReader::new(stderr.expect("piped")).lines().map_while(Result::ok) {
                        log(&owner, &line.chars().take(1000).collect::<String>());
                    }
                });
            }
            Err(error) => {
                log(id, &format!("cannot start: {error}"));
                me.failed(id);
            }
        }
    }

    /// Stops it, as when it is turned off.
    fn stop(&mut self, id: &str) {
        if let Some(extension) = self.extensions.get_mut(id) {
            extension.generation += 1;
            if let Some(mut running) = extension.running.take() {
                let _ = running.process.kill();
                let _ = running.process.wait();
                log(id, "stopped");
            }
        }
    }

    /// Counts a failure, and turns it off after too many.
    fn failed(&mut self, id: &str) {
        let settings = self.paths.settings.clone();
        let hurry = self.paths.hurry;
        let Some(extension) = self.extensions.get_mut(id) else {
            return;
        };
        let now = Instant::now();
        extension.failures.retain(|t| now.duration_since(*t) < FAILURES_WITHIN);
        extension.failures.push(now);
        extension.state = State::default();
        extension.dirty = true;
        let count = extension.failures.len();
        if count >= FAILURES {
            log(id, &format!("failed {count} times in 10 minutes: turned off"));
            let _ = settings::turn_off(&settings, id);
            extension.next_start = now + Duration::from_secs(86400);
        } else {
            extension.next_start = now + Duration::from_secs(BACKOFF[(count - 1).min(BACKOFF.len() - 1)]) / hurry;
        }
    }

    /// Starts what is on and was given what it asks for, stops the rest, and
    /// tells the shell of every extension there is.
    fn sync(host: &Arc<Mutex<Host>>, me: &mut Host) {
        let settings = settings::read(&me.paths.settings);
        let mut catalog = Vec::new();
        let mut wanted = BTreeMap::new();
        let mut folders: Vec<PathBuf> = std::fs::read_dir(&me.paths.extensions)
            .map(|entries| {
                entries
                    .filter_map(Result::ok)
                    .map(|e| e.path())
                    .filter(|p| p.is_dir())
                    .collect()
            })
            .unwrap_or_default();
        folders.sort();
        for folder in folders {
            let folder_name = folder
                .file_name()
                .and_then(|n| n.to_str())
                .unwrap_or_default()
                .to_string();
            match manifest::load(&folder) {
                Err(problem) => {
                    catalog.push(json!({ "id": folder_name, "name": folder_name, "state": "broken" }));
                    if settings.on.contains(&folder_name) {
                        log(&folder_name, &problem);
                    }
                }
                Ok(manifest) => {
                    let asked: Vec<String> = manifest.permissions.iter().map(|p| p.name()).collect();
                    let given = settings.granted.get(&manifest.id).cloned().unwrap_or_default();
                    let allowed = asked.iter().all(|p| given.contains(p));
                    let on = settings.on.contains(&manifest.id);
                    let state = match (on, allowed) {
                        (false, _) => "off",
                        (true, false) => "asks",
                        (true, true) => "on",
                    };
                    catalog.push(
                        json!({ "id": manifest.id, "name": manifest.name, "version": manifest.version,
                                         "permissions": asked, "state": state }),
                    );
                    if on && allowed {
                        wanted.insert(manifest.id.clone(), manifest);
                    }
                }
            }
        }
        let gone: Vec<String> = me
            .extensions
            .keys()
            .filter(|id| !wanted.contains_key(*id))
            .cloned()
            .collect();
        for id in gone {
            me.stop(&id);
            me.extensions.remove(&id);
            me.send(&json!({ "gone": id }));
        }
        let now = Instant::now();
        for (id, manifest) in wanted {
            let changed = me.extensions.get(&id).is_some_and(|e| e.manifest != manifest);
            if changed {
                me.stop(&id);
            }
            let extension = me.extensions.entry(id.clone()).or_insert_with(|| Extension {
                manifest: manifest.clone(),
                state: State::default(),
                dirty: true,
                running: None,
                generation: 0,
                failures: Vec::new(),
                next_start: now,
                notified: Vec::new(),
            });
            extension.manifest = manifest;
            if extension.running.is_none() && now >= extension.next_start {
                Host::start(host, me, &id);
            }
        }
        let catalog = Value::Array(catalog);
        if catalog != me.catalog_sent {
            me.send(&json!({ "catalog": catalog }));
            if me.shell.is_some() {
                me.catalog_sent = catalog;
            }
        }
    }

    /// One that has not said hello in time is stopped, and counts as failing.
    fn check_hellos(&mut self) {
        let within = HELLO_WITHIN / self.paths.hurry;
        for (id, extension) in self.extensions.iter_mut() {
            if let Some(running) = extension.running.as_mut() {
                if !running.hello && running.started.elapsed() > within {
                    log(id, "said no hello in 10 seconds: stopped");
                    let _ = running.process.kill();
                }
            }
        }
    }

    /// Gives the shell the state of each that changed, once a tick.
    fn flush(&mut self) {
        let lines: Vec<Value> = self
            .extensions
            .iter_mut()
            .filter(|(_, e)| e.dirty)
            .map(|(id, e)| {
                e.dirty = false;
                e.state.to_json(id, &e.manifest.name)
            })
            .collect();
        for line in lines {
            self.send(&line);
        }
    }
}

/// A line of at most MAX_LINE bytes, without its end; Err for a longer one,
/// whose rest is skipped; None at the end.
fn read_line(reader: &mut impl BufRead) -> Option<Result<String, String>> {
    let mut buffer = Vec::new();
    let read = reader
        .by_ref()
        .take(protocol::MAX_LINE as u64 + 1)
        .read_until(b'\n', &mut buffer)
        .ok()?;
    if read == 0 {
        return None;
    }
    if buffer.last() == Some(&b'\n') {
        buffer.pop();
        return Some(String::from_utf8(buffer).map_err(|_| "a line is not UTF-8".to_string()));
    }
    if buffer.len() > protocol::MAX_LINE {
        let mut rest = Vec::new();
        let _ = reader.read_until(b'\n', &mut rest);
        return Some(Err("a line longer than 64 KiB".into()));
    }
    Some(String::from_utf8(buffer).map_err(|_| "a line is not UTF-8".to_string()))
}

/// What an extension says, until it ends.
fn read_extension(host: Arc<Mutex<Host>>, id: String, generation: u64, stdout: impl Read) {
    let mut reader = BufReader::new(stdout);
    while let Some(line) = read_line(&mut reader) {
        let mut me = lock(&host);
        let folder = match me.extensions.get(&id) {
            Some(extension) if extension.generation == generation => extension.manifest.folder.clone(),
            _ => return,
        };
        let data = me.paths.data.join(&id);
        let line = match line {
            Ok(line) => line,
            Err(problem) => {
                log(&id, &problem);
                continue;
            }
        };
        let parsed = protocol::parse(
            &line,
            &Places {
                folder: &folder,
                data: &data,
            },
        );
        let extension = me.extensions.get_mut(&id).expect("there");
        let hello = extension.running.as_ref().is_some_and(|r| r.hello);
        match parsed {
            Err(problem) => log(&id, &problem),
            Ok(Message::Hello(api)) if api == protocol::API => {
                if let Some(running) = extension.running.as_mut() {
                    running.hello = true;
                }
            }
            Ok(Message::Hello(api)) => log(&id, &format!("says API {api}, not {}", protocol::API)),
            Ok(_) if !hello => log(&id, "spoke before its hello"),
            Ok(Message::Notify { summary, body }) => {
                let now = Instant::now();
                extension
                    .notified
                    .retain(|t| now.duration_since(*t) < Duration::from_secs(60));
                if extension.notified.len() >= NOTIFICATIONS {
                    log(&id, "more than 5 notifications a minute: dropped");
                } else {
                    extension.notified.push(now);
                    notify(&extension.manifest.name, &summary, &body);
                }
            }
            Ok(message) => match extension.state.apply(message) {
                Ok(()) => extension.dirty = true,
                Err(problem) => log(&id, &problem),
            },
        }
    }
    let mut me = lock(&host);
    let Some(extension) = me.extensions.get_mut(&id) else {
        return;
    };
    if extension.generation != generation {
        return;
    }
    if let Some(mut running) = extension.running.take() {
        let _ = running.process.kill();
        let status = running.process.wait().map(|s| s.to_string()).unwrap_or_default();
        log(&id, &format!("ended: {status}"));
    }
    me.failed(&id);
}

/// A notification, as the extension's, through the session's server.
fn notify(name: &str, summary: &str, body: &str) {
    let _ = Command::new("gdbus")
        .args([
            "call",
            "--session",
            "--dest",
            "org.freedesktop.Notifications",
            "--object-path",
            "/org/freedesktop/Notifications",
            "--method",
            "org.freedesktop.Notifications.Notify",
            name,
            "0",
            "",
            summary,
            body,
            "[]",
            "{}",
            "-1",
        ])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .map(|mut child| thread::spawn(move || child.wait()));
}

/// What the person did, from the shell, to the extension it is for:
/// {"id": ID, "event": {...}}.
fn read_shell(host: Arc<Mutex<Host>>, shell: UnixStream) {
    let mut reader = BufReader::new(shell);
    while let Some(Ok(line)) = read_line(&mut reader) {
        let Ok(value) = serde_json::from_str::<Value>(&line) else {
            continue;
        };
        let (Some(id), Some(event)) = (value["id"].as_str(), value.get("event").filter(|e| e.is_object())) else {
            continue;
        };
        let mut me = lock(&host);
        if let Some(running) = me
            .extensions
            .get_mut(id)
            .and_then(|e| e.running.as_mut())
            .filter(|r| r.hello)
        {
            let _ = running
                .stdin
                .write_all(format!("{}\n", json!({ "event": event })).as_bytes());
        }
    }
    lock(&host).shell = None;
}

fn main() {
    let host = Arc::new(Mutex::new(Host {
        paths: Paths::from_env(),
        extensions: BTreeMap::new(),
        shell: None,
        catalog_sent: Value::Null,
        generation: 0,
    }));
    for tick in 0u64.. {
        {
            let mut me = lock(&host);
            if me.shell.is_none() && tick % 10 == 0 {
                if let Ok(shell) = UnixStream::connect(&me.paths.socket) {
                    if let Ok(reader) = shell.try_clone() {
                        let host = Arc::clone(&host);
                        thread::spawn(move || read_shell(host, reader));
                        me.shell = Some(shell);
                        me.catalog_sent = Value::Null;
                        for extension in me.extensions.values_mut() {
                            extension.dirty = true;
                        }
                    }
                }
            }
            let every = if me.paths.hurry > 1 { 2 } else { 20 };
            if tick % every == 0 {
                Host::sync(&host, &mut me);
            }
            me.check_hellos();
            me.flush();
        }
        thread::sleep(TICK);
    }
}
