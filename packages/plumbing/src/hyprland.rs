// What Hyprland tells on its socket, as `hyprctl -j` prints it, without a
// process for each question.

use serde_json::Value;
use std::io::{Read, Write};
use std::os::unix::net::UnixStream;
use std::path::PathBuf;
use std::time::Duration;

/// Hyprland's socket NAME, such as .socket.sock for questions and
/// .socket2.sock for events, of the instance this session runs; None outside.
pub fn socket(name: &str) -> Option<PathBuf> {
    let signature = std::env::var_os("HYPRLAND_INSTANCE_SIGNATURE")?;
    let runtime = std::env::var_os("XDG_RUNTIME_DIR")?;
    Some(PathBuf::from(runtime).join("hypr").join(signature).join(name))
}

/// Hyprland's answer to WHAT, such as activewindow, clients or monitors, as
/// JSON; None without an answer within `wait`.
pub fn ask(what: &str, wait: Duration) -> Option<Value> {
    let mut stream = UnixStream::connect(socket(".socket.sock")?).ok()?;
    stream.set_read_timeout(Some(wait)).ok()?;
    stream.set_write_timeout(Some(wait)).ok()?;
    stream.write_all(format!("j/{what}").as_bytes()).ok()?;
    let mut answer = Vec::new();
    stream.read_to_end(&mut answer).ok()?;
    serde_json::from_slice(&answer).ok()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::net::UnixListener;

    #[test]
    fn a_question_is_asked_as_hyprctl_j_asks_it() {
        let runtime = std::env::temp_dir().join(format!("plumbing-hyprland-{}", std::process::id()));
        let folder = runtime.join("hypr/test");
        std::fs::create_dir_all(&folder).unwrap();
        let server = UnixListener::bind(folder.join(".socket.sock")).unwrap();
        let answering = std::thread::spawn(move || {
            let (mut client, _) = server.accept().unwrap();
            let mut asked = [0; 64];
            let n = client.read(&mut asked).unwrap();
            client.write_all(br#"{"class": "org.example.App"}"#).unwrap();
            String::from_utf8_lossy(&asked[..n]).into_owned()
        });
        // SAFETY: the only test of this crate that reads these variables.
        unsafe {
            std::env::set_var("XDG_RUNTIME_DIR", &runtime);
            std::env::set_var("HYPRLAND_INSTANCE_SIGNATURE", "test");
        }
        let answer = ask("activewindow", Duration::from_secs(5));
        assert_eq!(answering.join().unwrap(), "j/activewindow");
        assert_eq!(answer.unwrap()["class"], "org.example.App");
        std::fs::remove_dir_all(runtime).unwrap();
    }
}
