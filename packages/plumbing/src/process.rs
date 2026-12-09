// The programs a program starts.

use std::process::Child;

/// A process, asked to end, and waited for.
pub fn terminate(child: &mut Child) {
    if let Ok(None) = child.try_wait() {
        // SAFETY: a signal to a child process not yet waited for.
        unsafe { libc::kill(child.id() as i32, libc::SIGTERM) };
    }
    let _ = child.wait();
}
