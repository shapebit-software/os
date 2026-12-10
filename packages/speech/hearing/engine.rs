// The engine that writes the audio down: shapebit-speech-model.service, through its
// socket, where there is one, which keeps the model loaded between
// recordings; otherwise, as in development, an engine of its own,
// speech-engine, loaded for this one. Either reads the audio live, as it
// comes, or a whole recording at once; and says each line of what it heard.
//
// Its lines and its end come to hear as events, named by the engine's number,
// so that those of an engine dropped since are left out. Audio goes to it from
// a thread of its own, so hear never waits for it; how much waits is counted.

use std::fs::File;
use std::io::{BufRead, BufReader, Read, Write};
use std::os::unix::net::UnixStream;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::Arc;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::mpsc::{Sender, channel};

use serde_json::{Value, json};

use crate::Event;

/// The engine's side: the service's connection, or the engine's process.
enum Side {
    Service(UnixStream),
    Process(Child),
}

pub struct Engine {
    pub number: u64,
    /// Whether it goes over the whole recording, rather than along with the person.
    pub rerun: bool,
    side: Side,
    /// The live audio's way to the engine, until its end.
    audio: Option<Sender<Vec<u8>>>,
    /// The audio that waits for the engine, in bytes.
    waiting: Arc<AtomicUsize>,
}

/// Where the service listens (shapebit-speech-model.socket).
fn service() -> PathBuf {
    std::env::var_os("XDG_RUNTIME_DIR")
        .map(PathBuf::from)
        .unwrap_or_default()
        .join("speech-model.sock")
}

fn is_socket(path: &Path) -> bool {
    use std::os::unix::fs::FileTypeExt;
    std::fs::metadata(path).is_ok_and(|m| m.file_type().is_socket())
}

impl Engine {
    /// An engine, live, or for the recording at `recording`; None when it
    /// cannot start.
    pub fn start(number: u64, recording: Option<&Path>, models: &Path, events: &Sender<Event>) -> Option<Engine> {
        let recording = match recording {
            Some(path) => Some(File::open(path).ok()?),
            None => None,
        };
        let rerun = recording.is_some();
        let path = service();
        let (side, input, output): (Side, Box<dyn Write + Send>, Box<dyn Read + Send>) = if is_socket(&path) {
            let mut stream = UnixStream::connect(&path).ok()?;
            // What the recording is, on a line of its own before it.
            writeln!(stream, "{}", json!({"recorded": rerun})).ok()?;
            let input = stream.try_clone().ok()?;
            let output = stream.try_clone().ok()?;
            (
                Side::Service(stream),
                Box::new(Closing::Socket(input)),
                Box::new(output),
            )
        } else {
            let program =
                std::env::var("SPEECH_ENGINE").unwrap_or_else(|_| "/usr/libexec/shapebit/speech-engine".into());
            let mut command = Command::new("setpriv");
            command.args(["--pdeathsig", "TERM"]).arg(program);
            if rerun {
                command.arg("--recorded");
            }
            let mut child = command
                .arg(models)
                .stdin(Stdio::piped())
                .stdout(Stdio::piped())
                .stderr(Stdio::null())
                .spawn()
                .ok()?;
            let input = child.stdin.take()?;
            let output = child.stdout.take()?;
            (Side::Process(child), Box::new(Closing::Pipe(input)), Box::new(output))
        };
        let waiting = Arc::new(AtomicUsize::new(0));
        let audio = match recording {
            Some(recording) => {
                feed(recording, input);
                None
            }
            None => Some(send(input, waiting.clone(), number, events.clone())),
        };
        listen(output, number, matches!(side, Side::Service(_)), events.clone());
        Some(Engine {
            number,
            rerun,
            side,
            audio,
            waiting,
        })
    }

    /// Live audio, for the engine, until its end, and how much waits for it now.
    pub fn give(&self, data: &[u8]) -> usize {
        if let Some(audio) = &self.audio {
            self.waiting.fetch_add(data.len(), Ordering::Relaxed);
            let _ = audio.send(data.to_vec());
        }
        self.waiting.load(Ordering::Relaxed)
    }

    /// The end of the live audio, once what waits has gone: the last phrase
    /// comes out.
    pub fn end_audio(&mut self) {
        self.audio = None;
    }

    /// Whether it ended as it should, once its output has: the service said
    /// so (`said_end`), or the process ended well.
    pub fn succeeded(&mut self, said_end: bool) -> bool {
        match &mut self.side {
            Side::Service(_) => said_end,
            Side::Process(child) => child.wait().is_ok_and(|s| s.success()),
        }
    }

    /// Stopped, if it has not ended.
    pub fn stop(mut self) {
        self.audio = None;
        match &mut self.side {
            Side::Service(stream) => {
                let _ = stream.shutdown(std::net::Shutdown::Both);
            }
            Side::Process(child) => {
                if let Ok(None) = child.try_wait() {
                    // SAFETY: a signal to the engine's process, not yet waited for.
                    unsafe { libc::kill(child.id() as i32, libc::SIGTERM) };
                }
                let _ = child.wait();
            }
        }
    }
}

/// The engine's input, which ends when this is dropped: a pipe closes, a
/// socket says it has sent all.
enum Closing {
    Pipe(std::process::ChildStdin),
    Socket(UnixStream),
}

impl Write for Closing {
    fn write(&mut self, data: &[u8]) -> std::io::Result<usize> {
        match self {
            Closing::Pipe(pipe) => pipe.write(data),
            Closing::Socket(socket) => socket.write(data),
        }
    }

    fn flush(&mut self) -> std::io::Result<()> {
        Ok(())
    }
}

impl Drop for Closing {
    fn drop(&mut self) {
        if let Closing::Socket(socket) = self {
            let _ = socket.shutdown(std::net::Shutdown::Write);
        }
    }
}

/// A whole recording, to the engine, then its end.
fn feed(mut recording: File, mut input: Box<dyn Write + Send>) {
    std::thread::spawn(move || {
        let _ = std::io::copy(&mut recording, &mut input);
    });
}

/// The live audio's way to the engine, which tells when the engine cannot
/// take it.
fn send(
    mut input: Box<dyn Write + Send>,
    waiting: Arc<AtomicUsize>,
    number: u64,
    events: Sender<Event>,
) -> Sender<Vec<u8>> {
    let (audio, incoming) = channel::<Vec<u8>>();
    std::thread::spawn(move || {
        for data in incoming {
            if input.write_all(&data).is_err() {
                let _ = events.send(Event::EngineLost(number));
                return;
            }
            waiting.fetch_sub(data.len(), Ordering::Relaxed);
        }
    });
    audio
}

/// The engine's lines, then its end; through the service, whether it said
/// it had written the recording down to its end, a last line not passed on.
fn listen(output: Box<dyn Read + Send>, number: u64, service: bool, events: Sender<Event>) {
    std::thread::spawn(move || {
        let mut said_end = false;
        for line in BufReader::new(output).lines() {
            let Ok(line) = line else { break };
            let end = service
                && serde_json::from_str::<Value>(&line)
                    .is_ok_and(|m| m.get("end").and_then(Value::as_bool) == Some(true));
            if end {
                said_end = true;
                break;
            }
            if events.send(Event::EngineSaid(number, line)).is_err() {
                return;
            }
        }
        let _ = events.send(Event::EngineEnded(number, said_end));
    });
}
