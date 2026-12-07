// Dictation: hears what the person says (speech/hearing/main.rs) and puts it into the text
// field that has the focus, but only if the same field still has it when the text
// is ready, so that it never lands somewhere the person did not mean. Run for one
// dictation, it talks over its standard input and output, one JSON line at a time.
//
// It is the Wayland input method for as long as it runs (method.rs), for two
// things that nothing else offers: applications tell an input method when a
// text field has the focus and what kind it is, and text committed to a field
// cannot press shortcuts, as typed keys can. Password fields never get the
// text. Should another input method be running, it does without, and inserts
// nothing.
//
// Usage: dictate [--copy | --only-copy] | dictate --tidy
// --copy also copies the text, so that it is never lost: the bar's dictation does,
// while dictation for an application's own field only inserts. --only-copy never
// inserts. Without either, text with no field to go to is only in "done".
//
// While the person speaks, the words so far, phrase by phrase, show in the field that has the focus,
// as a draft that is not yet in it (an input method's preedit), where the field
// allows it and the words may go there; otherwise only the shell shows them.
//
// From the shell, {"do": ...}: "stop"; "discard", which ends it. The end
// of the input discards, as do SIGINT and SIGTERM.
//
// To the shell: hear's "listening" and "writing", as it says them; its "draft",
// with "inline": true while the field shows it; and
// at the end, {"state": "done", "text": ..., "inserted": bool, "copied": bool,
// "app": ...}; {"state": "nothing"}; or {"state": "failed"}.
//
// --tidy puts a tidied version (overlay/Dictation.qml) in the place of what
// dictation inserted last, only where the field with the focus still ends, at the
// cursor, with that text: not a secret field, nor one that moved on. In, first
// {"text": ...}, what was inserted; then {"draft": ...}, the tidied text so far,
// shown as a draft in its place, the inserted text gone; {"done": ...}, the tidied
// text, which goes in; or {"restore": true}, the inserted text back. Out:
// {"state": "ready"}, it is there to tidy; {"state": "gone"}, it is not, and the
// field is left as it was; {"state": "moved"}, the focus left the field while the
// draft showed; {"state": "tidied"}.
//
// Each source of events, the shell, hear, the compositor, and signals, has a
// thread that tells the main one, in order, on one channel.

mod method;
mod text;

use std::io::{BufRead, BufReader, Read, Write};
use std::os::fd::FromRawFd;
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::atomic::{AtomicI32, Ordering};
use std::sync::mpsc::{Receiver, RecvTimeoutError, Sender, channel};
use std::time::{Duration, Instant};

use serde_json::{Map, Value, json};
use wayland_protocols_misc::zwp_input_method_v2::client::zwp_input_method_v2::ZwpInputMethodV2;

use crate::method::{Field, Method};
use crate::text::{clean, punctuated};

/// Installed, beside this program.
const HEAR: &str = "/usr/libexec/desktop/hear";

pub enum Event {
    /// A line from the shell; None at the end of the input.
    Command(Option<String>),
    /// A line from hear; None when it has ended.
    Heard(Option<String>),
    /// The compositor's input method, bound.
    Bound(ZwpInputMethodV2),
    /// The field, as the compositor told it.
    Field(Field),
    /// The compositor has gone.
    Gone,
    /// SIGINT or SIGTERM.
    Signal,
}

/// One JSON line to the shell.
fn emit(message: &Value) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{message}").and_then(|_| out.flush());
}

/// Tells `events` each line `source` gives, then None at its end.
fn lines(source: impl Read + Send + 'static, events: Sender<Event>, event: fn(Option<String>) -> Event) {
    std::thread::spawn(move || {
        for line in BufReader::new(source).lines() {
            let Ok(line) = line else { break };
            if events.send(event(Some(line))).is_err() {
                return;
            }
        }
        let _ = events.send(event(None));
    });
}

// The pipe's end that SIGINT and SIGTERM write to.
static WAKE: AtomicI32 = AtomicI32::new(-1);

extern "C" fn woken(_: libc::c_int) {
    // SAFETY: write is safe in a signal handler, to the pipe made before.
    unsafe { libc::write(WAKE.load(Ordering::Relaxed), b"!".as_ptr().cast(), 1) };
}

/// SIGINT and SIGTERM, told as events rather than ending the program at once:
/// their handler writes to a pipe, which a thread reads. Not blocked, as a
/// blocked signal would stay blocked in the programs this one starts; a
/// handled one goes back to its default in them.
fn signals(events: Sender<Event>) {
    let mut ends = [0; 2];
    // SAFETY: pipe fills the two descriptors; the handler only writes to one.
    unsafe {
        if libc::pipe2(ends.as_mut_ptr(), libc::O_CLOEXEC) != 0 {
            return;
        }
        WAKE.store(ends[1], Ordering::Relaxed);
        let handler = woken as extern "C" fn(libc::c_int) as libc::sighandler_t;
        libc::signal(libc::SIGINT, handler);
        libc::signal(libc::SIGTERM, handler);
    }
    // SAFETY: the pipe's reading end, which nothing else owns.
    let mut wake = unsafe { std::fs::File::from_raw_fd(ends[0]) };
    std::thread::spawn(move || {
        if wake.read(&mut [0]).is_ok_and(|n| n > 0) {
            let _ = events.send(Event::Signal);
        }
    });
}

/// The focused window, as Hyprland tells; empty with none.
fn focused_window() -> Map<String, Value> {
    let Ok(mut child) = Command::new("hyprctl")
        .args(["activewindow", "-j"])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
    else {
        return Map::new();
    };
    let mut output = String::new();
    let mut stdout = child.stdout.take().expect("hyprctl's output");
    let reading = std::thread::spawn(move || stdout.read_to_string(&mut output).map(|_| output));
    let end = Instant::now() + Duration::from_secs(2);
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Some(status),
            Ok(None) if Instant::now() < end => std::thread::sleep(Duration::from_millis(10)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                break None;
            }
        }
    };
    let output = reading.join().ok().and_then(Result::ok).unwrap_or_default();
    match (status, serde_json::from_str(&output)) {
        (Some(status), Ok(Value::Object(window))) if status.success() => window,
        _ => Map::new(),
    }
}

/// The focused window and field, to tell if the person has moved.
type Place = (Option<String>, u64);

struct Dictation {
    copy: bool,
    only_copy: bool,
    method: Method,
    state: String,
    target: Option<Place>,
    // The draft: as hear said it, and the field that shows it, if one does.
    draft: Option<Map<String, Value>>,
    shown: Option<u64>,
    hearing: Child,
    to_hearing: Option<ChildStdin>,
}

impl Dictation {
    fn new(copy: bool, only_copy: bool, events: &Sender<Event>) -> Dictation {
        let method = Method::connect(events.clone());
        let hear = std::env::var("DICTATION_HEAR").unwrap_or_else(|_| HEAR.to_string());
        // What is under way ends with this, so the microphone never stays open.
        let mut hearing = match Command::new("setpriv")
            .args(["--pdeathsig", "TERM"])
            .arg(hear)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()
        {
            Ok(child) => child,
            Err(_) => {
                emit(&json!({"state": "failed"}));
                std::process::exit(1);
            }
        };
        let to_hearing = hearing.stdin.take();
        lines(
            hearing.stdout.take().expect("hear's output"),
            events.clone(),
            Event::Heard,
        );
        Dictation {
            copy: copy || only_copy,
            only_copy,
            method,
            state: "listening".into(),
            target: None,
            draft: None,
            shown: None,
            hearing,
            to_hearing,
        }
    }

    fn finish(&mut self, code: i32) -> ! {
        self.hide_draft();
        if let Ok(None) = self.hearing.try_wait() {
            // SAFETY: a signal to hear's process, which has not been waited for.
            unsafe { libc::kill(self.hearing.id() as i32, libc::SIGTERM) };
        }
        let _ = self.hearing.wait();
        std::process::exit(code);
    }

    fn handle(&mut self, event: Event) {
        match event {
            Event::Command(None) | Event::Signal => self.finish(130),
            Event::Command(Some(line)) => self.commanded(&line),
            Event::Heard(None) => {
                // Ended with no words: it could not listen, or write them down.
                if self.state == "listening" || self.state == "writing" {
                    emit(&json!({"state": "failed"}));
                    self.finish(1);
                }
            }
            Event::Heard(Some(line)) => self.heard(&line),
            Event::Bound(method) => self.method.bound(method),
            Event::Field(field) => {
                self.method.field = field;
                self.place_draft(false);
            }
            Event::Gone => {
                self.method.gone();
                self.place_draft(false);
            }
        }
    }

    // Commands ------------------------------------------------------------

    fn commanded(&mut self, line: &str) {
        let Ok(message) = serde_json::from_str::<Value>(line) else {
            return;
        };
        match message.get("do").and_then(Value::as_str) {
            Some("discard") => self.finish(130),
            Some("stop") if self.state == "listening" => {
                // Where the words were meant to go is where the focus was at the stop.
                self.target = Some(self.place());
                self.tell_hearing("stop");
            }
            _ => {}
        }
    }

    // Hearing -------------------------------------------------------------

    fn tell_hearing(&mut self, what: &str) {
        if let Some(to_hearing) = &mut self.to_hearing {
            let _ = writeln!(to_hearing, "{}", json!({"do": what})).and_then(|_| to_hearing.flush());
        }
    }

    fn heard(&mut self, line: &str) {
        let Ok(Value::Object(mut message)) = serde_json::from_str::<Value>(line) else {
            return;
        };
        let state = message.get("state").and_then(Value::as_str).unwrap_or("").to_string();
        let text = message.get("text").and_then(Value::as_str).unwrap_or("").to_string();
        if state == "writing" && self.target.is_none() {
            // It stopped by itself, after a long silence.
            self.target = Some(self.place());
        }
        match state.as_str() {
            "draft" => {
                message.insert("text".into(), punctuated(&text).into());
                self.draft = Some(message);
                self.place_draft(true);
            }
            "listening" | "writing" => {
                self.state = state;
                emit(&Value::Object(message));
            }
            "done" | "nothing" => self.written(&punctuated(&clean(&text))),
            _ => {}
        }
    }

    // The draft -----------------------------------------------------------

    /// In the field that has the focus, if the words may go there; moved along
    /// with the focus, and gone from a field that may no longer get them.
    fn place_draft(&mut self, changed: bool) {
        let Some(draft) = self.draft.clone() else { return };
        let field = &self.method.field;
        // After the stop, only the field that had the focus then may get them.
        let may = !self.only_copy
            && field.active
            && !field.secret()
            && (self.state == "listening"
                || self.state == "writing" && self.target.as_ref().is_some_and(|t| t.1 == field.activations));
        let shows = may.then_some(field.activations);
        if shows == self.shown && !changed {
            return;
        }
        if shows.is_some() {
            let words: Vec<&str> = ["text", "tail"]
                .iter()
                .filter_map(|k| draft.get(*k).and_then(Value::as_str))
                .filter(|part| !part.is_empty())
                .collect();
            self.method.draft(&words.join(" "));
        } else {
            self.hide_draft();
        }
        self.shown = shows;
        let mut told = draft;
        told.insert("inline".into(), shows.is_some().into());
        emit(&Value::Object(told));
    }

    fn hide_draft(&mut self) {
        // A field that lost the focus has dropped it already.
        let field = &self.method.field;
        if self
            .shown
            .is_some_and(|shown| field.active && field.activations == shown)
        {
            self.method.draft("");
        }
        self.shown = None;
    }

    // Delivering ----------------------------------------------------------

    fn place(&self) -> Place {
        let address = focused_window()
            .get("address")
            .and_then(Value::as_str)
            .map(String::from);
        (address, self.method.field.activations)
    }

    fn written(&mut self, text: &str) -> ! {
        if text.is_empty() {
            emit(&json!({"state": "nothing"}));
            self.finish(0);
        }
        let app = focused_window()
            .get("class")
            .and_then(Value::as_str)
            .unwrap_or("")
            .to_string();
        let field = &self.method.field;
        let mut inserted = false;
        if !self.only_copy && Some(self.place()) == self.target && field.active && !field.secret() {
            // It takes the place of the draft.
            self.method.commit(text);
            self.shown = None;
            inserted = true;
        }
        if self.copy {
            if let Ok(mut child) = Command::new("wl-copy").stdin(Stdio::piped()).spawn() {
                if let Some(mut input) = child.stdin.take() {
                    let _ = input.write_all(text.as_bytes());
                }
                let _ = child.wait();
            }
        }
        emit(&json!({"state": "done", "text": text, "inserted": inserted, "copied": self.copy, "app": app}));
        self.finish(0);
    }

    fn run(mut self, events: Receiver<Event>) -> ! {
        loop {
            match events.recv() {
                Ok(event) => self.handle(event),
                Err(_) => self.finish(1),
            }
        }
    }
}

/// dictate --tidy: the tidied text in the place of what dictation inserted.
struct Tidying {
    method: Method,
    // What was inserted, from the first line; the field it is in, by its
    // focus; and whether the inserted text is gone from it.
    original: Option<String>,
    field: Option<u64>,
    taken: bool,
}

impl Tidying {
    /// How long the field may take to tell its text.
    const WAIT: Duration = Duration::from_secs(2);

    fn end(&self, state: &str, code: i32) -> ! {
        if !state.is_empty() {
            emit(&json!({"state": state}));
        }
        std::process::exit(code);
    }

    /// The inserted text back, if it went, and no draft left.
    fn restore(&self, code: i32) -> ! {
        if self.taken && self.here() {
            self.method.replace(0, self.original.as_deref().unwrap_or(""), false);
        }
        self.end("", code);
    }

    fn here(&self) -> bool {
        let field = &self.method.field;
        field.active && Some(field.activations) == self.field
    }

    fn moved_or_gone(&self) -> &'static str {
        if self.taken { "moved" } else { "gone" }
    }

    /// Once the text and the field's are known: ready, or gone.
    fn check(&mut self) {
        let field = &self.method.field;
        let Some(original) = &self.original else { return };
        if self.field.is_some() || field.commits == 0 {
            return;
        }
        let ends = field
            .told_before
            .as_ref()
            .is_some_and(|before| before.ends_with(original.as_str()));
        if field.active && !field.secret() && ends {
            self.field = Some(field.activations);
            emit(&json!({"state": "ready"}));
        } else {
            self.end("gone", 0);
        }
    }

    fn handle(&mut self, event: Event) {
        match event {
            Event::Command(None) | Event::Signal => self.restore(130),
            Event::Command(Some(line)) => self.commanded(&line),
            Event::Bound(method) => self.method.bound(method),
            Event::Field(field) => {
                self.method.field = field;
                if self.field.is_none() {
                    self.check();
                } else if self.taken && !self.here() {
                    // The draft went with the focus; the inserted text is gone from there.
                    self.end("moved", 1);
                }
            }
            Event::Gone => self.end(self.moved_or_gone(), 1),
            Event::Heard(_) => {}
        }
    }

    fn commanded(&mut self, line: &str) {
        let Ok(message) = serde_json::from_str::<Value>(line) else {
            return;
        };
        let Some(original) = self.original.clone() else {
            self.original = Some(message.get("text").and_then(Value::as_str).unwrap_or("").to_string());
            self.check();
            return;
        };
        if message.get("restore").and_then(Value::as_bool) == Some(true) {
            self.restore(0);
        }
        if self.field.is_none() {
            return;
        }
        if !self.here() {
            self.end(self.moved_or_gone(), 1);
        }
        // The first time, the inserted text goes; a draft takes the place of
        // the last one.
        let length = if self.taken { 0 } else { original.len() as u32 };
        self.taken = true;
        if let Some(done) = message.get("done").and_then(Value::as_str) {
            self.method.replace(length, &clean(done), false);
            self.end("tidied", 0);
        } else if let Some(draft) = message.get("draft").and_then(Value::as_str) {
            self.method.replace(length, &clean(draft), true);
        }
    }

    fn run(mut self, events: Receiver<Event>) -> ! {
        if !self.method.connected() {
            self.end("gone", 0);
        }
        let mut waited = Duration::ZERO;
        let tick = Duration::from_millis(100);
        loop {
            match events.recv_timeout(tick) {
                Ok(event) => self.handle(event),
                Err(RecvTimeoutError::Timeout) => {
                    if self.field.is_none() && self.original.is_some() {
                        waited += tick;
                        if waited >= Self::WAIT {
                            self.end("gone", 0);
                        }
                    }
                }
                Err(RecvTimeoutError::Disconnected) => self.end("", 1),
            }
        }
    }
}

fn main() {
    let arguments: Vec<String> = std::env::args().skip(1).collect();
    let given = |name: &str| arguments.iter().any(|a| a == name);
    let (events, received) = channel();
    signals(events.clone());
    lines(std::io::stdin(), events.clone(), Event::Command);
    if given("--tidy") {
        let method = Method::connect(events);
        Tidying {
            method,
            original: None,
            field: None,
            taken: false,
        }
        .run(received);
    }
    Dictation::new(given("--copy"), given("--only-copy"), &events).run(received);
}
