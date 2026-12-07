// Hears the microphone and writes down what is said, for dictation (dictation/input/main.rs)
// and the assistant (assistant/conversation/Assistant.qml). It only turns speech into words:
// where they go is for whoever runs it. It talks over its standard input and output,
// one JSON line at a time.
//
// The engine writes it down with Parakeet, downloaded as an extra (extras/extra),
// while the person speaks: each phrase when they pause, so the words so far come
// phrase by phrase, a draft only ever shown. Parakeet tells its 25 languages
// apart by itself. The engine is speech-model.service, which keeps Parakeet loaded
// between recordings as Settings says (engine.rs). At dictation's stop, it goes over the whole
// recording once more (AGAIN_UP_TO), for the words that go in; so it does too should
// the engine fail or fall behind. Without Parakeet, nothing can be written down, so
// it fails before it listens.
//
// Audio stays in the runtime directory, and it is gone at the end.
//
// Usage: hear [--converse]
//
// By default it hears until "stop", and ends with {"state": "done", "text": ...}, or
// with "nothing", or "failed".
//
// --converse is the assistant's voice mode: it hears on, and each time the person
// stops speaking for a moment, what they said goes out as {"state": "heard",
// "text": ...}, a request of its own. The engine, which tells speech from noise,
// says when they stopped: its phrase is out and no other has begun; then a quiet
// moment (SPEECH_TURN_PAUSE) ends it, or, where it is never quiet, as with a
// fan, a longer wait (SPEECH_TURN_LONGEST). How the person sounds, and how the
// words end, change the moment (words.rs's pause_scale): the engine's Smart Turn hears from
// the voice whether they are done, and words that lead on, such as "and" or "że",
// or a comma, say they are not, whatever the voice. It ends with "stop", which delivers
// what is left as "done", or after a minute without speech, with "nothing". No
// recording is kept: should the live engine fail, it ends with "failed", as going
// over the recording again would say what was heard once more.
//
// In, {"do": ...}: "stop", "discard"; in voice mode also "pause", while the
// assistant plays its sound (assistant/conversation/Assistant.qml), so that it
// does not hear itself, and "resume". The end of the input discards, as do SIGINT and SIGTERM.
//
// Out: {"state": "listening", "level": 0..1, "quiet": bool, "idle": bool};
// {"state": "speaking"}, a phrase has begun; {"state": "draft", "text": ...,
// "tail": ""}, the words of the phrases so far, with each that ends;
// {"state": "writing"}; {"state": "heard", "text": ...};
// and at the end, {"state": "done", "text": ...}, {"state": "nothing"}, or
// {"state": "failed"}.
//
// Each source of events, the shell, the microphone, the engine, and signals,
// has a thread that tells the main one, in order, on one channel; the main
// one also looks at the time every 50 ms.

mod engine;
mod words;

use std::fs::File;
use std::io::{BufRead, BufReader, Read, Write};
use std::os::fd::FromRawFd;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicI32, Ordering};
use std::sync::mpsc::{RecvTimeoutError, Sender, channel};
use std::time::{Duration, Instant};

use serde_json::{Value, json};

use crate::engine::Engine;
use crate::words::{clean, ending, pause_scale};

const RATE: u32 = 16000;
/// What counts as sound, of the largest sample's 32768.
const SOUND_PEAK: i32 = 600;
/// How much audio, in bytes, may wait for an engine that has stopped reading: 10 s.
const ENGINE_BACKLOG: usize = RATE as usize * 2 * 10;

pub enum Event {
    /// A line from the shell; None at the end of the input.
    Command(Option<String>),
    Signal,
    /// The microphone's audio; None when the recorder has ended.
    Audio(Option<Vec<u8>>),
    /// A line from the engine with this number.
    EngineSaid(u64, String),
    /// The engine has ended; whether the service said it was done.
    EngineEnded(u64, bool),
    /// The engine could not take the audio.
    EngineLost(u64),
}

/// A number of seconds from the environment, or its default.
fn seconds(name: &str, default: f64) -> Duration {
    let value = std::env::var(name)
        .ok()
        .and_then(|v| v.parse::<f64>().ok())
        .unwrap_or(default);
    Duration::from_secs_f64(value.max(0.0))
}

/// What the environment sets: how hear waits, and where its parts are.
struct Settings {
    parakeet: PathBuf,
    sounds: bool,
    // Silence: until the microphone seems not to hear; after speech, until
    // asking if the person is still there; and until stopping by itself.
    quiet: Duration,
    idle: Duration,
    give_up: Duration,
    // In voice mode: a pause this long ends what the person says, a little
    // longer than the engine's pause between phrases; this long ends it where
    // it is never quiet; and this long without speech ends the mode.
    turn_pause: Duration,
    turn_longest: Duration,
    converse_quiet: Duration,
    // How long the last phrase may take after the stop.
    engine_wait: Duration,
    // Dictation's recording, up to this long, is written down once more at the
    // stop, whole (speech-engine --recorded): better words and punctuation than
    // its live phrases, for a wait of about a tenth of its length.
    again_up_to: f64,
}

impl Settings {
    fn read() -> Settings {
        Settings {
            parakeet: std::env::var_os("SPEECH_PARAKEET").map_or("/var/lib/extras/parakeet".into(), PathBuf::from),
            sounds: std::env::var_os("SPEECH_SOUNDS").is_some_and(|v| !v.is_empty()),
            quiet: seconds("SPEECH_QUIET", 4.0),
            idle: seconds("SPEECH_IDLE", 60.0),
            give_up: seconds("SPEECH_GIVE_UP", 120.0),
            turn_pause: seconds("SPEECH_TURN_PAUSE", 1.2),
            turn_longest: seconds("SPEECH_TURN_LONGEST", 2.5),
            converse_quiet: seconds("SPEECH_CONVERSE_QUIET", 60.0),
            engine_wait: seconds("SPEECH_ENGINE_WAIT", 30.0),
            again_up_to: seconds("SPEECH_AGAIN_UP_TO", 60.0).as_secs_f64(),
        }
    }
}

fn emit(message: Value) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{message}").and_then(|_| out.flush());
}

/// Tells `events` each line `source` gives, then None at its end.
fn lines(source: impl Read + Send + 'static, events: Sender<Event>) {
    std::thread::spawn(move || {
        for line in BufReader::new(source).lines() {
            let Ok(line) = line else { break };
            if events.send(Event::Command(Some(line))).is_err() {
                return;
            }
        }
        let _ = events.send(Event::Command(None));
    });
}

// The pipe's end that SIGINT and SIGTERM write to.
static WAKE: AtomicI32 = AtomicI32::new(-1);

extern "C" fn woken(_: libc::c_int) {
    // SAFETY: write is safe in a signal handler, to the pipe made before.
    unsafe { libc::write(WAKE.load(Ordering::Relaxed), b"!".as_ptr().cast(), 1) };
}

/// SIGINT and SIGTERM, told as events: their handler writes to a pipe, which
/// a thread reads. Not blocked, as a blocked signal would stay blocked in the
/// programs this one starts; a handled one goes back to its default in them.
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
    let mut wake = unsafe { File::from_raw_fd(ends[0]) };
    std::thread::spawn(move || {
        if wake.read(&mut [0]).is_ok_and(|n| n > 0) {
            let _ = events.send(Event::Signal);
        }
    });
}

/// A process, asked to end.
fn terminate(child: &mut Child) {
    if let Ok(None) = child.try_wait() {
        // SAFETY: a signal to a child process not yet waited for.
        unsafe { libc::kill(child.id() as i32, libc::SIGTERM) };
    }
    let _ = child.wait();
}

/// A folder of hear's own in the runtime directory.
fn work_folder() -> PathBuf {
    use std::os::unix::fs::DirBuilderExt;
    let runtime = std::env::var_os("XDG_RUNTIME_DIR").map_or(std::env::temp_dir(), PathBuf::from);
    let mut tries = 0u32;
    loop {
        let nanos = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .map_or(0, |d| d.subsec_nanos());
        let path = runtime.join(format!("hearing-{}-{nanos:x}", std::process::id()));
        match std::fs::DirBuilder::new().mode(0o700).create(&path) {
            Ok(()) => return path,
            Err(_) if tries < 100 => tries += 1,
            Err(error) => {
                eprintln!("hear: {}: {error}", path.display());
                emit(json!({"state": "failed"}));
                std::process::exit(1);
            }
        }
    }
}

/// A soft tone, as a WAV file's bytes: rising, or falling.
fn tone(rising: bool) -> Vec<u8> {
    let frequency = if rising { 660.0 } else { 440.0 };
    let count = RATE / 8;
    let mut wav = Vec::with_capacity(44 + count as usize * 2);
    let data = count * 2;
    for part in [
        &b"RIFF"[..],
        &(36 + data).to_le_bytes(),
        b"WAVEfmt ",
        &16u32.to_le_bytes(),
        &1u16.to_le_bytes(),
        &1u16.to_le_bytes(),
        &RATE.to_le_bytes(),
        &(RATE * 2).to_le_bytes(),
        &2u16.to_le_bytes(),
        &16u16.to_le_bytes(),
        b"data",
        &data.to_le_bytes(),
    ] {
        wav.extend_from_slice(part);
    }
    use std::f64::consts::PI;
    for n in 0..count {
        let n = n as f64;
        let value = 5000.0 * (2.0 * PI * frequency * n / RATE as f64).sin() * (PI * n / count as f64).sin();
        wav.extend_from_slice(&(value as i16).to_le_bytes());
    }
    wav
}

struct Hearing {
    converse: bool,
    settings: Settings,
    events: Sender<Event>,
    work: PathBuf,
    state: &'static str,
    recorder: Option<Child>,
    audio: Option<File>,
    engine: Option<Engine>,
    // The engines started, so that each one's events are its own.
    engines: u64,
    // When the last phrase must be out by, after the stop.
    engine_by: Option<Instant>,
    phrases: Vec<String>,
    stopping: bool,
    last_level: Option<Instant>,
    peak: i32,
    last_sound: Instant,
    heard: bool,
    // In voice mode: when the engine last finished a phrase, whether one has
    // begun since, and when it last heard speech at all.
    last_final: Instant,
    last_speech: Instant,
    in_phrase: bool,
    paused: bool,
    // How likely the person is done, as the engine's Smart Turn heard the
    // last phrase, or None where it does not judge.
    turn: Option<f64>,
}

impl Hearing {
    fn new(converse: bool, events: Sender<Event>) -> Hearing {
        let now = Instant::now();
        Hearing {
            converse,
            settings: Settings::read(),
            events,
            work: work_folder(),
            state: "",
            recorder: None,
            audio: None,
            engine: None,
            engines: 0,
            engine_by: None,
            phrases: Vec::new(),
            stopping: false,
            last_level: None,
            peak: 0,
            last_sound: now,
            heard: false,
            last_final: now,
            last_speech: now,
            in_phrase: false,
            paused: false,
            turn: None,
        }
    }

    fn audio_path(&self) -> PathBuf {
        self.work.join("audio.raw")
    }

    fn finish(&mut self, code: i32) -> ! {
        if let Some(mut recorder) = self.recorder.take() {
            terminate(&mut recorder);
        }
        if let Some(engine) = self.engine.take() {
            engine.stop();
        }
        let _ = std::fs::remove_dir_all(&self.work);
        std::process::exit(code);
    }

    fn sound(&self, rising: bool) {
        if !self.settings.sounds {
            return;
        }
        let path = self.work.join(format!("tone-{rising}.wav"));
        if !path.exists() && std::fs::write(&path, tone(rising)).is_err() {
            return;
        }
        if let Ok(mut player) = Command::new("pw-play").arg(&path).stderr(Stdio::null()).spawn() {
            std::thread::spawn(move || player.wait());
        }
    }

    // Commands ------------------------------------------------------------

    fn commanded(&mut self, line: &str) {
        let Ok(message) = serde_json::from_str::<Value>(line) else {
            return;
        };
        match message.get("do").and_then(Value::as_str) {
            Some("discard") => self.finish(130),
            Some("stop") if self.state == "listening" => self.stop_listening(),
            Some("pause") if self.converse => self.paused = true,
            Some("resume") if self.converse && self.paused => {
                // A minute without speech counts from now.
                self.paused = false;
                self.last_sound = Instant::now();
                self.last_speech = self.last_sound;
            }
            _ => {}
        }
    }

    // Listening -----------------------------------------------------------

    fn listen(&mut self) {
        if !self.settings.parakeet.is_dir() {
            // Offered only with it; it may have been removed since.
            self.failed();
        }
        // As the engine reads it: 16 kHz mono 16-bit samples, with no header.
        self.audio = File::create(self.audio_path()).ok();
        // What is under way ends with this, so the microphone never stays open.
        let rate = RATE.to_string();
        let started = Command::new("setpriv")
            .args([
                "--pdeathsig",
                "TERM",
                "pw-record",
                "--rate",
                &rate,
                "--channels",
                "1",
                "--format",
                "s16",
            ])
            .args(["--raw", "-"])
            .stdin(Stdio::null())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn();
        let Ok(mut recorder) = started else { self.failed() };
        let mut output = recorder.stdout.take().expect("the recorder's output");
        let events = self.events.clone();
        std::thread::spawn(move || {
            let mut buffer = [0; 8192];
            while let Ok(read @ 1..) = output.read(&mut buffer) {
                if events.send(Event::Audio(Some(buffer[..read].to_vec()))).is_err() {
                    return;
                }
            }
            let _ = events.send(Event::Audio(None));
        });
        self.recorder = Some(recorder);
        if !self.start_engine(None) {
            self.engine_lost();
        }
        self.sound(true);
        self.state = "listening";
        self.report_level();
    }

    fn recording(&mut self, data: Vec<u8>) {
        if self.paused {
            return;
        }
        if !self.converse {
            if let Some(audio) = &mut self.audio {
                let _ = audio.write_all(&data);
            }
        }
        self.to_engine(&data);
        let peak = data
            .chunks_exact(2)
            .map(|s| i32::from(i16::from_le_bytes([s[0], s[1]])).abs())
            .max();
        if let Some(peak) = peak {
            self.peak = self.peak.max(peak);
            if peak >= SOUND_PEAK {
                self.heard = true;
                self.last_sound = Instant::now();
            }
        }
    }

    fn recorded(&mut self) {
        if let Some(mut recorder) = self.recorder.take() {
            let _ = recorder.wait();
        }
        self.audio = None;
        let size = std::fs::metadata(self.audio_path()).map_or(0, |m| m.len());
        if !self.stopping || self.converse && self.engine.is_none() {
            self.failed();
        } else if !self.heard {
            // Given nothing but silence, a model can still invent words.
            self.drop_engine();
            self.written("");
        } else if self.engine.is_some()
            && (self.converse || size as f64 > self.settings.again_up_to * f64::from(RATE) * 2.0)
        {
            // Voice mode keeps no recording; a long one keeps its live phrases.
            self.end_engine_input();
        } else {
            self.drop_engine();
            self.write_down();
        }
    }

    fn report_level(&mut self) {
        if self.paused {
            return;
        }
        let now = Instant::now();
        if self
            .last_level
            .is_some_and(|last| now - last < Duration::from_millis(80))
        {
            return;
        }
        self.last_level = Some(now);
        let silent = now - self.last_sound;
        let level = (f64::from(self.peak) / 12000.0).min(1.0);
        emit(json!({
            "state": "listening",
            "level": (level * 100.0).round() / 100.0,
            "quiet": !self.heard && silent >= self.settings.quiet,
            "idle": self.heard && silent >= self.settings.idle,
        }));
        self.peak = 0;
        if self.converse {
            if now - self.last_speech >= self.settings.converse_quiet {
                self.stop_listening();
            } else if !self.phrases.is_empty() && !self.in_phrase && self.turn_over(silent, now - self.last_final) {
                // The person stopped: what they said is a request, and listening goes on.
                emit(json!({"state": "heard", "text": self.phrases.join(" ")}));
                self.phrases.clear();
            }
        } else if silent >= self.settings.give_up {
            self.stop_listening();
        }
    }

    /// Whether the person is done, after this long quiet and this long since
    /// the last phrase: sooner after a finished sentence, later after words
    /// that lead on.
    fn turn_over(&self, silent: Duration, since_phrase: Duration) -> bool {
        let scale = pause_scale(ending(&self.phrases.join(" ")), self.turn);
        silent >= self.settings.turn_pause.mul_f64(scale) || since_phrase >= self.settings.turn_longest.mul_f64(scale)
    }

    fn stop_listening(&mut self) {
        self.stopping = true;
        self.sound(false);
        self.state = "writing";
        emit(json!({"state": "writing"}));
        if let Some(recorder) = &self.recorder {
            // SAFETY: a signal to the recorder, not yet waited for.
            unsafe { libc::kill(recorder.id() as i32, libc::SIGTERM) };
        }
    }

    // The engine ----------------------------------------------------------

    /// Live, given the audio as it comes; or given the whole recording, at
    /// the stop. Whether it started.
    fn start_engine(&mut self, recording: Option<&Path>) -> bool {
        self.phrases.clear();
        self.engine_by = None;
        self.engines += 1;
        self.engine = Engine::start(self.engines, recording, &self.settings.parakeet, &self.events);
        self.engine.is_some()
    }

    fn to_engine(&mut self, data: &[u8]) {
        let Some(engine) = &self.engine else { return };
        if !engine.rerun && engine.give(data) > ENGINE_BACKLOG {
            self.engine_lost();
        }
    }

    /// While listening: voice mode ends, and dictation goes over it at the stop.
    fn engine_lost(&mut self) {
        self.drop_engine();
        if self.converse {
            self.failed();
        }
    }

    /// The last of the audio, then the end of it: the last phrase comes out.
    fn end_engine_input(&mut self) {
        if let Some(engine) = &mut self.engine {
            engine.end_audio();
        }
        self.engine_by = Some(Instant::now() + self.settings.engine_wait);
    }

    /// The engine goes over it all again at the stop: the recording is whole.
    fn drop_engine(&mut self) {
        if let Some(engine) = self.engine.take() {
            engine.stop();
        }
        self.phrases.clear();
    }

    fn engine_said(&mut self, line: &str) {
        let Ok(message) = serde_json::from_str::<Value>(line) else {
            return;
        };
        let rerun = self.engine.as_ref().is_some_and(|e| e.rerun);
        let final_text = message.get("final").and_then(Value::as_str);
        let speech = message.get("speech").is_some();
        if final_text.is_some() || speech {
            self.last_speech = Instant::now();
            self.in_phrase = speech;
        }
        // Going over the recording again, nobody is speaking, and there is no
        // draft to show.
        if let Some(text) = final_text {
            self.last_final = self.last_speech;
            self.turn = message.get("turn").and_then(Value::as_f64);
            let text = clean(text);
            if !text.is_empty() {
                self.phrases.push(text);
            }
            if !rerun {
                emit(json!({"state": "draft", "text": self.phrases.join(" "), "tail": ""}));
            }
        } else if speech && !rerun {
            emit(json!({"state": "speaking"}));
        }
    }

    fn engine_ended(&mut self, said_end: bool) {
        if !self.stopping || self.recorder.is_some() {
            self.engine_lost();
            return;
        }
        let Some(engine) = &mut self.engine else { return };
        let rerun = engine.rerun;
        if !engine.succeeded(said_end) {
            self.drop_engine();
            if rerun || self.converse {
                self.failed();
            }
            self.write_down();
            return;
        }
        self.engine = None;
        let said = self.phrases.join(" ");
        self.written(&said);
    }

    // Writing it down -----------------------------------------------------

    /// The engine goes over the whole recording: at dictation's stop, or
    /// after it failed or fell behind.
    fn write_down(&mut self) {
        self.state = "writing";
        emit(json!({"state": "writing"}));
        if !self.start_engine(Some(&self.audio_path())) {
            self.failed();
        }
    }

    fn failed(&mut self) -> ! {
        emit(json!({"state": "failed"}));
        self.finish(1);
    }

    fn written(&mut self, said: &str) -> ! {
        if said.is_empty() {
            emit(json!({"state": "nothing"}));
        } else {
            emit(json!({"state": "done", "text": said}));
        }
        self.finish(0);
    }

    // The loop ------------------------------------------------------------

    fn tick(&mut self) {
        if self.state == "listening" && !self.stopping {
            self.report_level();
        }
        if self.engine.is_some() && self.engine_by.is_some_and(|by| Instant::now() >= by) {
            self.drop_engine();
            self.write_down();
        }
    }

    fn handle(&mut self, event: Event) {
        let ours = |number: u64, engine: &Option<Engine>| engine.as_ref().is_some_and(|e| e.number == number);
        match event {
            Event::Command(None) | Event::Signal => self.finish(130),
            Event::Command(Some(line)) => self.commanded(&line),
            Event::Audio(Some(data)) => self.recording(data),
            Event::Audio(None) => self.recorded(),
            Event::EngineSaid(number, line) if ours(number, &self.engine) => self.engine_said(&line),
            Event::EngineEnded(number, said_end) if ours(number, &self.engine) => self.engine_ended(said_end),
            Event::EngineLost(number) if ours(number, &self.engine) => self.engine_lost(),
            _ => {}
        }
    }
}

fn main() {
    let converse = std::env::args().skip(1).any(|a| a == "--converse");
    let (events, received) = channel();
    signals(events.clone());
    lines(std::io::stdin(), events.clone());
    let mut hearing = Hearing::new(converse, events);
    hearing.listen();
    let tick = Duration::from_millis(50);
    loop {
        match received.recv_timeout(tick) {
            Ok(event) => hearing.handle(event),
            Err(RecvTimeoutError::Timeout) => {}
            Err(RecvTimeoutError::Disconnected) => hearing.finish(1),
        }
        hearing.tick();
    }
}
