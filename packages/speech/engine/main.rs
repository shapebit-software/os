// Live speech recognition for hear (hearing/), for one recording at a time: 16 kHz
// mono 16-bit audio comes in, and JSON lines go out. Silero finds where phrases end,
// and Parakeet writes each one down when it does. All the audio goes to Parakeet:
// Silero only says where to cut, as it can take a short phrase for silence, and those
// words would be lost. Each phrase is written down once, when it ends: going over it
// again as it goes on, for a draft, would keep the computer busy while the person
// speaks and could hold up the phrase's end. Nothing else in the image does this;
// sherpa-onnx runs both, through its C API (sherpa.rs).
//
// Usage:
//   speech-engine [--recorded] MODELS            one recording, on the standard input
//   speech-engine --serve MODELS                 speech-model.service: one recording
//                                                 per connection on the socket systemd
//                                                 passes, after a line of JSON,
//                                                 {"recorded": bool}
//   speech-engine --connect SOCKET [--recorded]  one recording, on the standard input,
//                                                 through the service, as the first does;
//                                                 for captions (accessibility's
//                                                 Captions.qml); hear speaks to the
//                                                 socket itself (hearing/engine.rs)
// MODELS is the folder of Parakeet's and Silero's files. --recorded is for a whole
// recording, once it is over, as dictation's at its stop: no phrase goes out as it
// comes; at the end, it is written down in pieces of up to 15 seconds, cut at its
// pauses, which Parakeet punctuates and spells better than the short phrases of
// live speech. One piece is no longer, as Parakeet drops words beyond 20 seconds.
//
// Loading Parakeet takes about two seconds and holds about 1.1 GB, so the service
// keeps it loaded between recordings: always, with Settings > Assistant's "Load the
// speech model" at "After sign-in", or else until it has been unused for the minutes
// chosen there; then it ends, and the socket starts it again with the next recording.
// It reads the setting as it waits, so a change counts at once. It ends by itself,
// as only it knows when it is unused.
//
// With the models comes Smart Turn (smart-turn.onnx), which hears from the voice
// whether the person is done, as a sentence ends rather than pauses (turn.rs). At
// each phrase's end, it judges the last 8 seconds, half a second past the speech,
// where it is surest; without it, it does not judge, and hear goes by the words alone.
//
// Out: {"speech": true}, a phrase has begun; {"final": ..., "turn": 0..1}, a phrase,
// written down, with how likely the person is done, when Smart Turn judges.
// It ends when the input ends and the last phrase is out. Through the service, a
// last {"end": true} says the recording was written down to its end; --connect
// passes on all but that, and fails without it.

mod features;
mod recording;

#[cfg(feature = "fake")]
mod fake;
#[cfg(feature = "sherpa")]
mod sherpa;
#[cfg(feature = "sherpa")]
mod turn;

#[cfg(feature = "fake")]
use fake::load;
#[cfg(feature = "sherpa")]
use sherpa::load;

#[cfg(not(any(feature = "fake", feature = "sherpa")))]
compile_error!("speech-engine needs a backend: the feature sherpa, or fake for the tests");

use std::io::{BufRead, BufReader, Read, Write};
use std::os::fd::{AsRawFd, FromRawFd};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::time::Instant;

use serde_json::{Map, Value, json};

use recording::{Models, recording};

pub const THREADS: i32 = 2;
pub const RATE: usize = 16000;
pub const WINDOW: usize = 512;
// A pause this long, in seconds, ends a phrase; and a phrase ends at this length, as
// going over a longer one takes too long on a small computer.
pub const PAUSE: f64 = 0.5;
pub const LONGEST_PHRASE: usize = 15;
// Dictation's settings: the person's changes over the package's defaults
// (the shell's services/preferences/SettingsFile.qml).
const DEFAULTS: &str = "/usr/share/desktop/shell/dictation/defaults.json";

fn settings_file() -> PathBuf {
    std::env::var_os("XDG_CONFIG_HOME")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
        .unwrap_or_else(|| PathBuf::from(std::env::var_os("HOME").unwrap_or_default()).join(".config"))
        .join("desktop/dictation.json")
}

/// The service checks the setting this often, in seconds, as it waits.
fn check_every() -> f64 {
    std::env::var("SPEECH_CHECK_EVERY")
        .ok()
        .and_then(|v| v.parse().ok())
        .unwrap_or(30.0)
}

/// How long, in seconds, the service stays unused before it ends, as Settings
/// says; None, for always.
fn kept_for() -> Option<f64> {
    let mut settings = Map::new();
    for path in [PathBuf::from(DEFAULTS), settings_file()] {
        if let Ok(Value::Object(values)) = std::fs::read(&path)
            .map_err(|_| ())
            .and_then(|t| serde_json::from_slice(&t).map_err(|_| ()))
        {
            settings.extend(values);
        }
    }
    if settings.get("speechModel").and_then(Value::as_str) == Some("ready") {
        return None;
    }
    let minutes = settings
        .get("speechModelMinutes")
        .and_then(Value::as_f64)
        .filter(|&m| m > 0.0);
    Some(60.0 * minutes.unwrap_or(10.0))
}

/// Whether `fd` has `events` within `seconds`.
fn ready(fd: i32, events: i16, seconds: f64) -> bool {
    let mut poll = libc::pollfd { fd, events, revents: 0 };
    // SAFETY: one pollfd, ours.
    unsafe { libc::poll(&mut poll, 1, (seconds * 1000.0) as i32) > 0 && poll.revents & events != 0 }
}

fn say(mut to: impl Write, message: Value) -> std::io::Result<()> {
    to.write_all(format!("{message}\n").as_bytes())
}

fn loaded(models: &Path) -> Option<Models> {
    load(models).map_err(|error| eprintln!("speech-engine: {error}")).ok()
}

fn serve(models: &Path) -> ExitCode {
    if std::env::var("LISTEN_FDS").as_deref() != Ok("1") {
        eprintln!("speech-engine --serve: needs the socket from systemd (speech-model.socket)");
        return ExitCode::FAILURE;
    }
    // SAFETY: the socket systemd passes, as fd 3 (sd_listen_fds).
    let listener = unsafe { UnixListener::from_raw_fd(3) };
    let Some(models) = loaded(models) else {
        return ExitCode::FAILURE;
    };
    let every = check_every();
    let mut last = Instant::now();
    loop {
        let left = match kept_for() {
            None => every,
            Some(keep) => keep - last.elapsed().as_secs_f64(),
        };
        if left <= 0.0 {
            return ExitCode::SUCCESS;
        }
        if !ready(listener.as_raw_fd(), libc::POLLIN, left.min(every)) {
            continue;
        }
        if let Ok((connection, _)) = listener.accept() {
            // Gone while it was said: the next recording.
            let _ = one(&models, connection);
            last = Instant::now();
        }
    }
}

/// One recording, through the service.
fn one(models: &Models, connection: UnixStream) -> std::io::Result<()> {
    // What the recording is, on a line of its own before it.
    let mut header = Vec::new();
    let mut byte = [0];
    while !header.ends_with(b"\n") && header.len() < 256 {
        if (&connection).read(&mut byte)? == 0 {
            break;
        }
        header.push(byte[0]);
    }
    let Ok(Value::Object(header)) = serde_json::from_slice(&header) else {
        return Ok(());
    };
    let recorded = header.get("recorded") == Some(&Value::Bool(true));
    let source = connection.try_clone()?;
    let fd = connection.as_raw_fd();
    // Closed, rather than only done sending: POLLHUP.
    let gone = || ready(fd, libc::POLLHUP, 0.0);
    if recording(models, source, |message| say(&connection, message), gone, recorded)? {
        say(&connection, json!({"end": true}))?;
    }
    Ok(())
}

/// The recording on the standard input, through the service, and what it says
/// on the standard output; fails unless it says it is done.
fn connect(path: &str, recorded: bool) -> ExitCode {
    let Ok(mut server) = UnixStream::connect(path) else {
        return ExitCode::FAILURE;
    };
    if say(&mut server, json!({"recorded": recorded})).is_err() {
        return ExitCode::FAILURE;
    }
    let Ok(mut input) = server.try_clone() else {
        return ExitCode::FAILURE;
    };
    std::thread::spawn(move || {
        if std::io::copy(&mut std::io::stdin().lock(), &mut input).is_ok() {
            let _ = input.shutdown(std::net::Shutdown::Write);
        }
    });
    let mut out = std::io::stdout().lock();
    for line in BufReader::new(&server).lines() {
        let Ok(line) = line else { break };
        let message: Value = serde_json::from_str(&line).unwrap_or_default();
        if message.get("end").and_then(Value::as_bool) == Some(true) {
            return ExitCode::SUCCESS;
        }
        if writeln!(out, "{line}").and_then(|()| out.flush()).is_err() {
            break;
        }
    }
    ExitCode::FAILURE
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    match args.iter().map(String::as_str).collect::<Vec<_>>().as_slice() {
        ["--serve", models] => serve(Path::new(models)),
        ["--connect", path, more @ ..] => connect(path, more.contains(&"--recorded")),
        [.., models] if !models.starts_with("--") => {
            let Some(models) = loaded(Path::new(models)) else {
                return ExitCode::FAILURE;
            };
            let recorded = args[0] == "--recorded";
            let mut out = std::io::stdout().lock();
            let said = |message| say(&mut out, message).and_then(|()| out.flush());
            match recording(&models, std::io::stdin(), said, || false, recorded) {
                Ok(_) => ExitCode::SUCCESS,
                Err(_) => ExitCode::FAILURE,
            }
        }
        _ => {
            eprintln!("usage: speech-engine [--recorded] MODELS | --serve MODELS | --connect SOCKET [--recorded]");
            ExitCode::from(2)
        }
    }
}
