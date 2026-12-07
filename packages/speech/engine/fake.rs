// Made-up models, for the tests (test_speech_model.py), with notes in FAKES:
// each load is noted; a phrase's words are the count of its samples; Silero
// hears speech in loud samples only, and never cuts, so the whole recording is
// the last phrase; Smart Turn, where its file is, is as likely as the loudest
// feature says, so loud and quiet differ.

use std::io::Write;
use std::path::{Path, PathBuf};

use crate::features::{FRAMES, MELS};
use crate::recording::{Detector, Judge, Models, Recognizer};

fn note(file: &str, line: &str) {
    let path = PathBuf::from(std::env::var_os("FAKES").unwrap_or_default()).join(file);
    let mut notes = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(path)
        .unwrap();
    writeln!(notes, "{line}").unwrap();
}

struct Counter;

impl Recognizer for Counter {
    fn write_down(&self, samples: &[f32]) -> String {
        format!("{} samples", samples.len())
    }
}

#[derive(Default)]
struct Loud {
    speech: bool,
}

impl Detector for Loud {
    fn accept(&mut self, window: &[f32]) {
        self.speech = self.speech || window.iter().any(|&s| s > 0.5);
    }
    fn empty(&self) -> bool {
        true
    }
    fn front(&self) -> (usize, usize) {
        unreachable!("never cuts")
    }
    fn pop(&mut self) {}
    fn detected(&self) -> bool {
        self.speech
    }
    fn flush(&mut self) {}
}

struct Loudest;

impl Judge for Loudest {
    fn judge(&self, features: &mut [f32]) -> Option<f32> {
        assert_eq!(features.len(), MELS * FRAMES);
        let loudest = features.iter().copied().fold(f32::NEG_INFINITY, f32::max);
        Some(1.0 / (1.0 + (-loudest).exp()))
    }
}

pub fn load(models: &Path) -> Result<Models, String> {
    note("loads", "load");
    let path = models.join("smart-turn.onnx");
    let turn: Option<Box<dyn Judge>> = path.is_file().then(|| {
        note("turn-loads", &path.to_string_lossy());
        Box::new(Loudest) as Box<dyn Judge>
    });
    Ok(Models {
        recognizer: Box::new(Counter),
        detector: Box::new(|| Box::new(Loud::default())),
        turn,
    })
}
