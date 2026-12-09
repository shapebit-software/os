// JSON lines, one message each, as the shell and the programs speak.

use serde_json::Value;
use std::io::{BufRead, BufReader, Read, Write};
use std::sync::mpsc::Sender;

/// One JSON line to standard output, at once.
pub fn emit(message: &Value) {
    let mut out = std::io::stdout().lock();
    let _ = writeln!(out, "{message}").and_then(|_| out.flush());
}

/// Tells `events` each line `source` gives, as `event` makes it, then
/// `event(None)` at its end; from a thread of its own.
pub fn read<E: Send + 'static>(
    source: impl Read + Send + 'static,
    events: Sender<E>,
    event: impl Fn(Option<String>) -> E + Send + 'static,
) {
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn each_line_is_told_then_the_end() {
        let (events, heard) = std::sync::mpsc::channel();
        read(&b"one\ntwo\n"[..], events, |line| line);
        let told: Vec<_> = heard.iter().collect();
        assert_eq!(told, [Some("one".to_string()), Some("two".to_string()), None]);
    }
}
