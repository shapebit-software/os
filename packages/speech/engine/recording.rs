// One recording, written down: Silero finds where phrases end, and Parakeet
// writes each one down when it does (main.rs says why).

use std::io::Read;
use std::sync::mpsc::channel;

use serde_json::{Value, json};

use crate::features::{TURN_SECONDS, mel_filters, turn_features};
use crate::{LONGEST_PHRASE, PAUSE, RATE, WINDOW};

/// What writes a phrase down: Parakeet.
pub trait Recognizer {
    fn write_down(&self, samples: &[f32]) -> String;
}

/// What finds where phrases end: Silero, which keeps what it heard.
pub trait Detector {
    fn accept(&mut self, window: &[f32]);
    fn empty(&self) -> bool;
    /// The first phrase found: where it starts, in samples, and how long it is.
    fn front(&self) -> (usize, usize);
    fn pop(&mut self);
    fn detected(&self) -> bool;
    fn flush(&mut self);
}

/// What hears from the voice whether the person is done: Smart Turn, given
/// its features, as likely as 0 to 1.
pub trait Judge {
    fn judge(&self, features: &mut [f32]) -> Option<f32>;
}

pub struct Models {
    pub recognizer: Box<dyn Recognizer>,
    /// A detector for each recording.
    pub detector: Box<dyn Fn() -> Box<dyn Detector>>,
    pub turn: Option<Box<dyn Judge>>,
}

/// A pause's half, in samples: where a phrase is cut, so that no word loses
/// its end.
fn half_pause() -> usize {
    (PAUSE / 2.0 * RATE as f64) as usize
}

struct Writing<'a, F: FnMut(Value) -> std::io::Result<()>> {
    models: &'a Models,
    filters: &'a [[f64; crate::features::MELS]],
    say: F,
    // The audio since the last cut, and where that cut was in the whole recording.
    heard: Vec<f32>,
    cut: usize,
    // The last seconds, for Smart Turn, and how much came in all.
    recent: Vec<f32>,
    total: usize,
    // A recording's pauses, where its pieces may end.
    pauses: Vec<usize>,
}

impl<F: FnMut(Value) -> std::io::Result<()>> Writing<'_, F> {
    fn phrase(&mut self, until: usize) -> std::io::Result<()> {
        let until = until.min(self.heard.len());
        let text = self.models.recognizer.write_down(&self.heard[..until]);
        self.heard.drain(..until);
        self.cut += until;
        if text.is_empty() {
            return Ok(());
        }
        let Some(turn) = &self.models.turn else {
            return (self.say)(json!({"final": text}));
        };
        // Half a second past the speech: the cut is a quarter past it.
        let end = self.total.min(self.cut + half_pause());
        let mut judged = self.recent[..self.recent.len().saturating_sub(self.total - end)].to_vec();
        let likely = if judged.is_empty() {
            None
        } else {
            let mut features = turn_features(&judged, self.filters);
            judged.clear();
            turn.judge(&mut features)
        };
        match likely {
            Some(likely) => (self.say)(json!({"final": text, "turn": (f64::from(likely) * 1000.0).round() / 1000.0})),
            None => (self.say)(json!({"final": text})),
        }
    }

    fn phrases(&mut self, detector: &mut dyn Detector, recorded: bool) -> std::io::Result<()> {
        while !detector.empty() {
            // In the middle of the pause, so that no word loses its end.
            let (start, length) = detector.front();
            let end = start + length + half_pause();
            detector.pop();
            if recorded {
                self.pauses.push(end);
            } else {
                self.phrase(end.saturating_sub(self.cut))?;
            }
        }
        Ok(())
    }

    /// The recording in pieces of up to LONGEST_PHRASE, each to its last
    /// pause within that, or cut there where it has none.
    fn pieces(&mut self) -> std::io::Result<()> {
        let longest = LONGEST_PHRASE * RATE;
        let length = self.heard.len();
        let mut start = 0;
        while start < length {
            let last_pause = self
                .pauses
                .iter()
                .copied()
                .filter(|&end| start < end && end <= (start + longest).min(length))
                .last();
            let end = if length - start <= longest {
                length
            } else {
                last_pause.unwrap_or(start + longest)
            };
            let text = self.models.recognizer.write_down(&self.heard[start..end]);
            if !text.is_empty() {
                (self.say)(json!({"final": text}))?;
            }
            start = end;
        }
        Ok(())
    }
}

/// Writes down one recording, read from `source` until it ends, and says what
/// it heard with `say`. Ok(false), with the last phrase not written down,
/// when the caller is `gone`; an error, when what it says cannot go.
pub fn recording(
    models: &Models,
    source: impl Read + Send + 'static,
    say: impl FnMut(Value) -> std::io::Result<()>,
    gone: impl Fn() -> bool,
    recorded: bool,
) -> std::io::Result<bool> {
    let mut detector = (models.detector)();
    // Read apart from the work, so that the caller can always write.
    let (chunks, incoming) = channel::<Option<Vec<u8>>>();
    let mut source = source;
    std::thread::spawn(move || {
        let mut buffer = [0; 8192];
        while let Ok(read @ 1..) = source.read(&mut buffer) {
            if chunks.send(Some(buffer[..read].to_vec())).is_err() {
                return;
            }
        }
        let _ = chunks.send(None);
    });
    let filters = if models.turn.is_some() {
        mel_filters()
    } else {
        Vec::new()
    };
    let mut writing = Writing {
        models,
        filters: &filters,
        say,
        heard: Vec::new(),
        cut: 0,
        recent: Vec::new(),
        total: 0,
        pauses: Vec::new(),
    };
    let mut pending: Vec<u8> = Vec::new();
    let mut speaking = false;
    let mut ended = false;
    while !ended {
        // All that came during the last pass, so that a slow pass cannot leave it behind.
        let mut chunk = incoming.recv().unwrap_or(None);
        loop {
            match chunk {
                Some(data) => pending.extend_from_slice(&data),
                None => {
                    ended = true;
                    break;
                }
            }
            match incoming.try_recv() {
                Ok(next) => chunk = next,
                Err(_) => break,
            }
        }
        let whole = pending.len() / (WINDOW * 2) * (WINDOW * 2);
        if whole > 0 {
            let audio: Vec<f32> = pending
                .drain(..whole)
                .collect::<Vec<u8>>()
                .chunks_exact(2)
                .map(|s| f32::from(i16::from_le_bytes([s[0], s[1]])) / 32768.0)
                .collect();
            writing.heard.extend_from_slice(&audio);
            writing.recent.extend_from_slice(&audio);
            let keep = RATE * (TURN_SECONDS + 2);
            if writing.recent.len() > keep {
                writing.recent.drain(..writing.recent.len() - keep);
            }
            writing.total += audio.len();
            for window in audio.chunks(WINDOW) {
                detector.accept(window);
            }
        }
        writing.phrases(detector.as_mut(), recorded)?;
        if recorded {
            continue;
        }
        // A long time with no phrase may still hold something.
        if !detector.detected() && writing.heard.len() >= LONGEST_PHRASE * RATE {
            writing.phrase(writing.heard.len())?;
        }
        if detector.detected() != speaking {
            speaking = !speaking;
            if speaking {
                (writing.say)(json!({"speech": true}))?;
            }
        }
    }
    // Discarded, rather than ended: nobody waits for the rest.
    if gone() {
        return Ok(false);
    }
    detector.flush();
    writing.phrases(detector.as_mut(), recorded)?;
    if recorded {
        writing.pieces()?;
    } else if !writing.heard.is_empty() {
        writing.phrase(writing.heard.len())?;
    }
    Ok(true)
}
