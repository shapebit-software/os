// What the service needs of the system: commands, run with a time limit;
// random ids; its folders; and JSON files, written whole.

use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use serde_json::Value;

/// How a command ended, when it ran.
pub struct Output {
    pub success: bool,
    pub stdout: String,
    pub stderr: String,
}

pub enum RunError {
    /// No such program.
    Missing,
    /// It didn't end in time, and was killed.
    Late,
    Other(std::io::Error),
}

/// Runs a command, with `input` on its standard input, or none; killed after
/// `timeout`.
pub fn run(argv: &[&str], input: Option<&str>, timeout: Duration) -> Result<Output, RunError> {
    let mut child = Command::new(argv[0])
        .args(&argv[1..])
        .stdin(if input.is_some() { Stdio::piped() } else { Stdio::null() })
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|error| match error.kind() {
            std::io::ErrorKind::NotFound => RunError::Missing,
            _ => RunError::Other(error),
        })?;
    if let (Some(text), Some(mut stdin)) = (input, child.stdin.take()) {
        let _ = stdin.write_all(text.as_bytes());
    }
    let reader = |pipe: Option<Box<dyn Read + Send>>| {
        std::thread::spawn(move || {
            let mut text = String::new();
            if let Some(mut pipe) = pipe {
                let mut bytes = Vec::new();
                let _ = pipe.read_to_end(&mut bytes);
                text = String::from_utf8_lossy(&bytes).into_owned();
            }
            text
        })
    };
    let stdout = reader(child.stdout.take().map(|p| Box::new(p) as Box<dyn Read + Send>));
    let stderr = reader(child.stderr.take().map(|p| Box::new(p) as Box<dyn Read + Send>));
    let deadline = Instant::now() + timeout;
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break status,
            Ok(None) if Instant::now() < deadline => std::thread::sleep(Duration::from_millis(10)),
            Ok(None) => {
                let _ = child.kill();
                let _ = child.wait();
                return Err(RunError::Late);
            }
            Err(error) => return Err(RunError::Other(error)),
        }
    };
    Ok(Output {
        success: status.success(),
        stdout: stdout.join().unwrap_or_default(),
        stderr: stderr.join().unwrap_or_default(),
    })
}

/// Runs a command for its effect alone, as `systemctl` is.
pub fn quietly(argv: &[&str], timeout: Duration) {
    let _ = run(argv, None, timeout);
}

/// Random bytes, from the kernel.
pub fn random(count: usize) -> Vec<u8> {
    let mut bytes = vec![0; count];
    if let Ok(mut file) = std::fs::File::open("/dev/urandom") {
        let _ = file.read_exact(&mut bytes);
    }
    bytes
}

/// A new id: 12 hexadecimal digits, as conversations and messages have.
pub fn new_id() -> String {
    random(6).iter().map(|b| format!("{b:02x}")).collect()
}

/// A UUID, version 4.
pub fn uuid() -> String {
    let mut b = random(16);
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    let hex: String = b.iter().map(|b| format!("{b:02x}")).collect();
    format!(
        "{}-{}-{}-{}-{}",
        &hex[..8],
        &hex[8..12],
        &hex[12..16],
        &hex[16..20],
        &hex[20..]
    )
}

/// Seconds since 1970, as stored.
pub fn now() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs_f64()
}

pub fn env(name: &str) -> Option<String> {
    std::env::var(name).ok().filter(|v| !v.is_empty())
}

pub fn home() -> PathBuf {
    PathBuf::from(env("HOME").unwrap_or_else(|| "/".to_string()))
}

/// An XDG folder, or its fallback under the home folder.
pub fn xdg(variable: &str, fallback: &str) -> PathBuf {
    env(variable)
        .map(PathBuf::from)
        .unwrap_or_else(|| home().join(fallback))
}

pub fn config() -> PathBuf {
    xdg("XDG_CONFIG_HOME", ".config")
}

pub fn runtime() -> PathBuf {
    PathBuf::from(env("XDG_RUNTIME_DIR").unwrap_or_else(|| "/tmp".to_string()))
}

/// A JSON file written whole: a reader never finds half of it.
pub fn write_json(path: &Path, value: &Value, pretty: bool) -> std::io::Result<()> {
    if let Some(parent) = path.parent() {
        std::fs::create_dir_all(parent)?;
    }
    let partial = path.with_extension("partial");
    let text = if pretty {
        serde_json::to_string_pretty(value)
    } else {
        serde_json::to_string(value)
    };
    std::fs::write(&partial, text.unwrap_or_default())?;
    std::fs::rename(partial, path)
}

/// A JSON file, or None if it is missing or not JSON.
pub fn read_json(path: &Path) -> Option<Value> {
    serde_json::from_str(&std::fs::read_to_string(path).ok()?).ok()
}

/// A text with its {name} placeholders filled.
pub fn fill(text: &str, values: &[(&str, &str)]) -> String {
    values.iter().fold(text.to_string(), |text, (name, value)| {
        text.replace(&format!("{{{name}}}"), value)
    })
}

/// JSON as Python's json.dumps writes it, as the models were shown it: with
/// a space after each comma and colon, and only ASCII.
pub fn dumps(value: &Value) -> String {
    match value {
        Value::Array(items) => format!("[{}]", items.iter().map(dumps).collect::<Vec<_>>().join(", ")),
        Value::Object(fields) => {
            let fields: Vec<String> = fields
                .iter()
                .map(|(k, v)| format!("{}: {}", dumps(&Value::String(k.clone())), dumps(v)))
                .collect();
            format!("{{{}}}", fields.join(", "))
        }
        Value::String(text) => {
            let mut escaped = String::new();
            for c in serde_json::to_string(text).unwrap_or_default().chars() {
                if c.is_ascii() {
                    escaped.push(c);
                } else {
                    let mut units = [0u16; 2];
                    for unit in c.encode_utf16(&mut units) {
                        escaped.push_str(&format!("\\u{unit:04x}"));
                    }
                }
            }
            escaped
        }
        other => other.to_string(),
    }
}

/// The first `count` characters of a text.
pub fn first(text: &str, count: usize) -> String {
    text.chars().take(count).collect()
}

/// Base64, standard with padding, or for URLs without it.
pub fn base64(data: &[u8], url: bool) -> String {
    let table: &[u8] = if url {
        b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    } else {
        b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    };
    let mut text = String::new();
    for chunk in data.chunks(3) {
        let n = chunk
            .iter()
            .enumerate()
            .fold(0u32, |n, (i, b)| n | (u32::from(*b) << (16 - 8 * i)));
        for i in 0..=chunk.len() {
            text.push(table[(n >> (18 - 6 * i) & 63) as usize] as char);
        }
        if !url {
            text.push_str(&"=".repeat(3 - chunk.len()));
        }
    }
    text
}

#[cfg(test)]
pub mod tests {
    use super::*;
    use std::sync::{Mutex, MutexGuard};

    static ENVIRONMENT: Mutex<()> = Mutex::new(());

    /// A test's environment: a folder of its own, and variables set for it
    /// alone, as the tests that set them run one at a time.
    pub struct Environment {
        pub folder: PathBuf,
        saved: Mutex<Vec<(String, Option<String>)>>,
        _turn: MutexGuard<'static, ()>,
    }

    impl Environment {
        pub fn new() -> Self {
            let turn = ENVIRONMENT.lock().unwrap_or_else(|e| e.into_inner());
            let folder = std::env::temp_dir().join(format!("assistant-test-{}", new_id()));
            std::fs::create_dir_all(&folder).unwrap();
            Environment {
                folder,
                saved: Mutex::default(),
                _turn: turn,
            }
        }

        pub fn set(&self, name: &str, value: impl AsRef<std::ffi::OsStr>) {
            self.saved
                .lock()
                .unwrap()
                .push((name.to_string(), std::env::var(name).ok()));
            // SAFETY: tests that change the environment hold ENVIRONMENT.
            unsafe { std::env::set_var(name, value) };
        }
    }

    impl Drop for Environment {
        fn drop(&mut self) {
            for (name, value) in self.saved.lock().unwrap().drain(..).rev() {
                // SAFETY: as in set.
                unsafe {
                    match value {
                        Some(value) => std::env::set_var(&name, value),
                        None => std::env::remove_var(&name),
                    }
                }
            }
            let _ = std::fs::remove_dir_all(&self.folder);
        }
    }

    #[test]
    fn base64_is_as_python_writes_it() {
        assert_eq!(base64(b"JPEG", false), "SlBFRw==");
        assert_eq!(base64(b"ab?>", true), "YWI_Pg");
        assert_eq!(base64(b"", false), "");
    }

    #[test]
    fn ids_are_twelve_hexadecimal_digits_and_uuids_version_four() {
        let id = new_id();
        assert!(id.len() == 12 && id.chars().all(|c| c.is_ascii_hexdigit()));
        let uuid = uuid();
        assert_eq!(uuid.len(), 36);
        assert_eq!(&uuid[14..15], "4");
    }

    #[test]
    fn json_is_written_as_python_writes_it() {
        let value: Value = serde_json::from_str(r#"{"percent": 30, "a": [1, "ż"], "b": {}}"#).unwrap();
        assert_eq!(dumps(&value), r#"{"percent": 30, "a": [1, "\u017c"], "b": {}}"#);
    }

    #[test]
    fn placeholders_are_filled() {
        assert_eq!(fill("{a} and {b}", &[("a", "1"), ("b", "2")]), "1 and 2");
    }
}
