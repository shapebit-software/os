// The microphone's level, for the bar's microphone (shell-extension/Audio.qml), which
// runs this only while an application already records from it, or while
// Settings > Sound shows the level: it hears the default microphone as one
// more stream, keeps nothing, and prints the peak, from 0 to 1, ten times a
// second, until it is stopped or the shell stops reading. PipeWire has no
// meter of its own to read, and the shell can't read raw audio, so this does.
//
// Usage: microphone-level

use std::io::{Read, Write};
use std::process::{Command, Stdio};

const RATE: usize = 8000;
// A tenth of a second of 16-bit samples.
const CHUNK: usize = RATE / 10 * 2;
// The peak shown as full; speech seldom reaches the 16-bit maximum.
const FULL: f64 = 12000.0;

/// The level of a chunk of 16-bit little-endian samples: its peak, from 0 to 1.
fn level(chunk: &[u8]) -> f64 {
    let peak = chunk
        .chunks_exact(2)
        .map(|s| i16::from_le_bytes([s[0], s[1]]).unsigned_abs())
        .max()
        .unwrap_or(0);
    (f64::from(peak) / FULL).min(1.0)
}

fn main() {
    // Named, so the shell knows this stream for its own and counts no one by it.
    let stream = r#"{ node.name = "microphone-level" node.description = "Microphone level" }"#;
    let Ok(mut recorder) = Command::new("pw-record")
        .args(["--rate", &RATE.to_string()])
        .args(["--channels", "1", "--format", "s16", "-P", stream, "-"])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
    else {
        std::process::exit(1);
    };
    let mut audio = recorder.stdout.take().expect("pw-record's output");
    let mut out = std::io::stdout().lock();
    let mut chunk = Vec::with_capacity(CHUNK);
    loop {
        chunk.clear();
        match (&mut audio).take(CHUNK as u64).read_to_end(&mut chunk) {
            Ok(0) | Err(_) => break,
            Ok(_) => {}
        }
        if writeln!(out, "{:.2}", level(&chunk)).and_then(|_| out.flush()).is_err() {
            break;
        }
    }
    let _ = recorder.kill();
    let _ = recorder.wait();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_chunks_level_is_its_peak_up_to_full() {
        let samples = |values: &[i16]| values.iter().flat_map(|v| v.to_le_bytes()).collect::<Vec<u8>>();
        assert_eq!(level(&samples(&[0, 0])), 0.0);
        assert_eq!(level(&samples(&[6000, -3000])), 0.5);
        assert_eq!(level(&samples(&[i16::MIN])), 1.0);
        assert_eq!(level(&[]), 0.0);
    }
}
