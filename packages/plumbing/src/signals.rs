// SIGINT and SIGTERM, as a call rather than the program's end at once.

use std::fs::File;
use std::io::Read;
use std::os::fd::FromRawFd;
use std::sync::atomic::{AtomicI32, Ordering};

// The pipe's end that SIGINT and SIGTERM write to.
static WAKE: AtomicI32 = AtomicI32::new(-1);

extern "C" fn woken(_: libc::c_int) {
    // SAFETY: write is safe in a signal handler, to the pipe made before.
    unsafe { libc::write(WAKE.load(Ordering::Relaxed), b"!".as_ptr().cast(), 1) };
}

/// Calls `stop`, from a thread of its own, at the first SIGINT or SIGTERM:
/// their handler writes to a pipe, which the thread reads. Not blocked, as a
/// blocked signal would stay blocked in the programs this one starts; a
/// handled one goes back to its default in them. Once in a program.
pub fn on_stop(stop: impl FnOnce() + Send + 'static) {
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
            stop();
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_term_signal_calls_stop_and_the_program_goes_on() {
        let (stopped, heard) = std::sync::mpsc::channel();
        on_stop(move || stopped.send(()).unwrap());
        // SAFETY: a signal to this process, which now handles it.
        unsafe { libc::kill(std::process::id() as i32, libc::SIGTERM) };
        assert!(heard.recv_timeout(std::time::Duration::from_secs(5)).is_ok());
    }
}
