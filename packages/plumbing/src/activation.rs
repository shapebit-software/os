// The listening socket systemd passes to a service its socket unit starts
// (sd_listen_fds(3)).

use std::os::fd::FromRawFd;
use std::os::unix::net::UnixListener;

/// The one socket systemd passed this process, or None.
pub fn listener() -> Option<UnixListener> {
    let own = std::env::var("LISTEN_PID").map_or(true, |pid| pid == std::process::id().to_string());
    if !own || std::env::var("LISTEN_FDS").as_deref() != Ok("1") {
        return None;
    }
    // SAFETY: systemd passes the listening socket as file descriptor 3.
    Some(unsafe { UnixListener::from_raw_fd(3) })
}
