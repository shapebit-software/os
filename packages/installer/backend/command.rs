// Runs external tools. Every argument list is built by the backend; nothing
// the frontend sends is ever executed.

use std::io::Write;
use std::process::{Command, Stdio};

use zbus::message::{Header, Message};
use zbus::names::ErrorName;

/// A failed step: a stable code for the frontend and a message without secrets.
#[derive(Debug, PartialEq)]
pub struct Failure {
    pub code: String,
    pub message: String,
}

pub fn failure(code: &str, message: impl Into<String>) -> Failure {
    Failure {
        code: code.into(),
        message: message.into(),
    }
}

/// The D-Bus error software.shapebit.Installer1.Error.<code>, which allows no hyphens.
impl zbus::DBusError for Failure {
    fn create_reply(&self, call: &Header<'_>) -> zbus::Result<Message> {
        Message::error(call, self.name()).build(&(self.message.as_str(),))
    }

    fn name(&self) -> ErrorName<'_> {
        ErrorName::from_string_unchecked(format!("{}.Error.{}", crate::NAME, self.code.replace('-', "_")))
    }

    fn description(&self) -> Option<&str> {
        Some(&self.message)
    }
}

// What the object server makes of its own errors.
impl From<zbus::Error> for Failure {
    fn from(error: zbus::Error) -> Self {
        failure("internal", error.to_string())
    }
}

/// Bytes that are overwritten before their memory is released.
#[derive(Default)]
pub struct Secret(pub Vec<u8>);

impl Secret {
    /// Room for `capacity` bytes, so that no reallocation leaves copies behind.
    pub fn with_capacity(capacity: usize) -> Self {
        Secret(Vec::with_capacity(capacity))
    }
}

impl Drop for Secret {
    fn drop(&mut self) {
        wipe(&mut self.0);
    }
}

pub fn wipe(bytes: &mut Vec<u8>) {
    for byte in bytes.iter_mut() {
        // Volatile, so that the compiler keeps the writes to memory about to be freed.
        unsafe { std::ptr::write_volatile(byte, 0) };
    }
    bytes.clear();
}

/// Runs argv to completion, with input on its standard input and env added to
/// its environment, and returns its standard output. Fails (command-failed)
/// if it cannot start or exits with an error.
pub fn run_with(argv: &[&str], input: &[u8], env: &[(&str, &str)]) -> Result<Vec<u8>, Failure> {
    let started = Command::new(argv[0])
        .args(&argv[1..])
        .envs(env.iter().copied())
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn();
    let mut child = started.map_err(|_| failure("command-failed", format!("{} could not be started", argv[0])))?;
    let mut stdin = child.stdin.take().expect("piped");
    // A tool that does not read its input closes it; its result says the rest.
    let _ = stdin.write_all(input);
    drop(stdin);
    let output = child
        .wait_with_output()
        .map_err(|_| failure("command-failed", format!("{} could not be waited for", argv[0])))?;
    if !output.status.success() {
        // The last line of standard error is the tool's own summary.
        let errors = String::from_utf8_lossy(&output.stderr);
        let detail = errors.trim().lines().last().unwrap_or_default();
        let code = output.status.code().unwrap_or(-1);
        return Err(failure(
            "command-failed",
            format!("{} failed ({code}): {detail}", argv[0]),
        ));
    }
    Ok(output.stdout)
}

pub fn run(argv: &[&str]) -> Result<Vec<u8>, Failure> {
    run_with(argv, b"", &[])
}

/// As run, but only whether it succeeded.
pub fn succeeds(argv: &[&str], input: &[u8]) -> bool {
    run_with(argv, input, &[]).is_ok()
}

/// Output as trimmed text.
pub fn text(output: Vec<u8>) -> String {
    String::from_utf8_lossy(&output).trim().to_string()
}
