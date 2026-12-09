// The installer's rules, which the D-Bus object (main.rs) exports: it
// validates requests, holds the secrets, and tracks the phase; an Engine does
// the work.

use std::collections::HashMap;
use std::io::{ErrorKind, Read, Write};
use std::os::fd::OwnedFd;
use std::os::unix::net::UnixStream;
use std::sync::LazyLock;
use std::thread;
use std::time::Duration;

use async_channel::Sender;
use regex::Regex;

use crate::command::{Failure, Secret, failure};
use crate::disks::{self, Disk};
use crate::engine::*;

const MAXIMUM_PASSWORD_SIZE: usize = 512;
const SECRET_LIFETIME: Duration = Duration::from_secs(60);

/// A secret on its way in: the read end of the channel from open_secret.
struct Channel {
    id: u64,
    kind: String,
    stream: UnixStream,
}

pub struct Installer {
    engine: Box<dyn Engine>,
    events: Sender<Event>,
    phase: &'static str,
    plan: Option<Plan>,
    channel: Option<Channel>,
    channels: u64, // Opened so far.
    recovery_key: Option<Secret>,
}

/// A connected pair of sockets, used as a one-way pipe: SELinux lets the bus
/// pass a service's sockets to its clients, but not its pipes. Both ends close
/// on exec, so no tool the backend runs inherits them.
fn pipe() -> Result<(UnixStream, UnixStream), Failure> {
    UnixStream::pair().map_err(|_| failure("internal", "Could not create a pipe"))
}

impl Installer {
    pub fn new(engine: Box<dyn Engine>, events: Sender<Event>) -> Self {
        Installer {
            engine,
            events,
            phase: IDLE,
            plan: None,
            channel: None,
            channels: 0,
            recovery_key: None,
        }
    }

    pub fn phase(&self) -> &'static str {
        self.phase
    }

    fn require(&self, phases: &[&str]) -> Result<(), Failure> {
        if phases.contains(&self.phase) {
            return Ok(());
        }
        Err(failure(
            "wrong-phase",
            format!("Not possible while the phase is {}", self.phase),
        ))
    }

    pub fn capabilities(&self) -> Capabilities {
        self.engine.capabilities()
    }

    pub fn disks(&self) -> Result<Vec<Disk>, Failure> {
        self.engine.disks()
    }

    pub fn networks(&self) -> Vec<Network> {
        self.engine.networks()
    }

    /// Connects with the wifi-password sent before, if the network needs one.
    pub fn connect_network(&mut self, ssid: &str) -> Result<(), Failure> {
        self.require(&[IDLE])?;
        // An open network needs no password, so none may have been sent.
        if self
            .channel
            .as_ref()
            .is_some_and(|channel| channel.kind == "wifi-password")
        {
            let password = self
                .take_secret("wifi-password")
                .ok_or_else(|| failure("no-password", "The Wi-Fi password was not received"))?;
            return self.engine.connect_network(ssid, &password.0);
        }
        self.engine.connect_network(ssid, b"")
    }

    /// A plan's values: strings, and homeSize. Discards a secret sent earlier.
    pub fn set_plan(&mut self, plan: &HashMap<String, String>) -> Result<(), Failure> {
        self.require(&[IDLE, FAILED])?;
        self.channel = None;
        self.plan = None;
        check_machine(&self.engine.capabilities())?;
        self.plan = Some(validate_plan(plan, &self.engine.disks()?)?);
        self.phase = IDLE;
        Ok(())
    }

    /// The write end of a one-way channel for a secret of this kind, which
    /// replaces the one open before.
    pub fn open_secret(&mut self, kind: &str) -> Result<OwnedFd, Failure> {
        self.require(&[IDLE])?;
        if kind != "owner-password" && kind != "wifi-password" {
            return Err(failure("unknown-secret", "Unknown secret kind"));
        }
        let (stream, write) = pipe()?;
        stream
            .set_nonblocking(true)
            .map_err(|_| failure("internal", "Could not create a pipe"))?;
        self.channels += 1;
        let id = self.channels;
        self.channel = Some(Channel {
            id,
            kind: kind.into(),
            stream,
        });
        // An unused channel does not stay open.
        let events = self.events.clone();
        thread::spawn(move || {
            thread::sleep(SECRET_LIFETIME);
            let _ = events.send_blocking(Event::Expired(id));
        });
        Ok(write.into())
    }

    /// The secret, if one of this kind arrived whole and is usable. Its
    /// channel is closed either way.
    fn take_secret(&mut self, kind: &str) -> Option<Secret> {
        let mut channel = self.channel.take()?;
        let mut secret = Secret::with_capacity(MAXIMUM_PASSWORD_SIZE + 256);
        let mut buffer = Secret(vec![0; 256]);
        let complete = loop {
            match channel.stream.read(&mut buffer.0) {
                // End of file: the frontend closed its end, so the secret is whole.
                Ok(0) => break true,
                Ok(count) if secret.0.len() + count <= MAXIMUM_PASSWORD_SIZE => {
                    secret.0.extend_from_slice(&buffer.0[..count])
                }
                Err(error) if error.kind() == ErrorKind::Interrupted => {}
                // Too long, or still open, or broken.
                _ => break false,
            }
        };
        let usable = channel.kind == kind
            && complete
            && !secret.0.is_empty()
            && !secret.0.contains(&b'\n')
            && !secret.0.contains(&0);
        usable.then_some(secret)
    }

    /// The destructive confirmation: disk must be the plan's.
    pub fn install(&mut self, disk: &str) -> Result<(), Failure> {
        self.require(&[IDLE])?;
        if self.plan.as_ref().is_none_or(|plan| plan.disk != disk) {
            return Err(failure("not-confirmed", "The confirmed disk is not the planned disk"));
        }
        let password = self
            .take_secret("owner-password")
            .ok_or_else(|| failure("no-password", "The owner password was not received"))?;
        let plan = self.plan.take().expect("planned");
        self.phase = VALIDATING;
        self.engine.install(&plan, &password.0, self.events.clone());
        Ok(())
    }

    /// Accepted until the disk is touched.
    pub fn cancel(&mut self) -> Result<(), Failure> {
        self.require(&[VALIDATING, PREPARING])?;
        self.engine.cancel();
        Ok(())
    }

    /// The read end of a one-way channel that carries the recovery key.
    pub fn take_recovery_key(&mut self) -> Result<OwnedFd, Failure> {
        self.require(&[AWAITING_ACKNOWLEDGEMENT])?;
        let (read, mut write) = pipe()?;
        // The key is far smaller than a socket's buffer, so this cannot block.
        let key = self
            .recovery_key
            .as_ref()
            .map(|key| key.0.as_slice())
            .unwrap_or_default();
        write
            .write_all(key)
            .map_err(|_| failure("internal", "Could not create a pipe"))?;
        Ok(read.into())
    }

    /// The user saved the recovery key; it is forgotten.
    pub fn acknowledge(&mut self) -> Result<(), Failure> {
        self.require(&[AWAITING_ACKNOWLEDGEMENT])?;
        self.recovery_key = None;
        self.phase = COMPLETED;
        Ok(())
    }

    pub fn reboot(&mut self) -> Result<(), Failure> {
        self.require(&[COMPLETED])?;
        self.engine.reboot();
        Ok(())
    }

    /// Takes in what the installation reported; a failure is returned to be
    /// signalled.
    pub fn apply(&mut self, event: Event) -> Option<Failure> {
        match event {
            Event::Phase(phase) => self.phase = phase,
            Event::Failed(failure) => {
                self.phase = FAILED;
                return Some(failure);
            }
            Event::Finished(key) => {
                self.recovery_key = Some(key);
                self.phase = AWAITING_ACKNOWLEDGEMENT;
            }
            Event::Expired(id) => {
                if self.phase == IDLE && self.channel.as_ref().is_some_and(|channel| channel.id == id) {
                    self.channel = None;
                }
            }
        }
        None
    }
}

fn pattern(regex: &str) -> Regex {
    Regex::new(regex).expect("valid")
}

static USER_NAME: LazyLock<Regex> = LazyLock::new(|| pattern("^[a-z][a-z0-9_-]{0,30}$"));
static CONTROL: LazyLock<Regex> = LazyLock::new(|| pattern("[\\x00-\\x1f\\x7f:]"));
// These become file contents and a path in the installed system's /etc.
static LOCALE: LazyLock<Regex> =
    LazyLock::new(|| pattern("^[A-Za-z]{1,8}(_[A-Za-z]{2,4})?(\\.[A-Za-z0-9-]{1,16})?(@[A-Za-z0-9]{1,16})?$"));
static LAYOUT: LazyLock<Regex> = LazyLock::new(|| pattern("^[a-z0-9_]{1,32}(\\([a-z0-9_-]{1,32}\\))?$"));
static TIME_ZONE: LazyLock<Regex> = LazyLock::new(|| pattern("^[A-Za-z0-9_+-]{1,32}(/[A-Za-z0-9_+-]{1,32}){0,2}$"));

/// Checks a plan from the frontend against the current disks.
pub fn validate_plan(plan: &HashMap<String, String>, disks: &[Disk]) -> Result<Plan, Failure> {
    let value = |key: &str| plan.get(key).cloned().unwrap_or_default();
    let disk = disks::resolve(disks, &value("disk"))?;
    let user_name = value("userName");
    if !USER_NAME.is_match(&user_name) || user_name == "root" {
        return Err(failure(
            "invalid-user-name",
            "The user name must start with a letter and use only a-z, 0-9, - and _",
        ));
    }
    let real_name = plan.get("realName").cloned().unwrap_or_else(|| user_name.clone());
    if real_name.is_empty() || real_name.chars().count() > 100 || CONTROL.is_match(&real_name) {
        return Err(failure(
            "invalid-real-name",
            "The name is empty, too long, or has unusable characters",
        ));
    }
    let setting = |key: &str, allowed: &Regex| {
        let setting = value(key);
        if !setting.is_empty() && !allowed.is_match(&setting) {
            return Err(failure("invalid-setting", format!("{key} has an unusable value")));
        }
        Ok(setting)
    };
    Ok(Plan {
        disk: disk.id,
        disk_size: disk.size,
        user_name,
        real_name,
        home_size: value("homeSize").parse().unwrap_or_default(),
        locale: setting("locale", &LOCALE)?,
        keyboard_layout: setting("keyboardLayout", &LAYOUT)?,
        time_zone: setting("timeZone", &TIME_ZONE)?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::disks::tests::LSBLK;
    use crate::simulation::Simulation;
    use async_channel::Receiver;

    const GOOD_DISK: &str = "wwn-0x5000000000000001"; // In the simulation.

    fn plan(pairs: &[(&str, &str)]) -> HashMap<String, String> {
        pairs
            .iter()
            .map(|(key, value)| (key.to_string(), value.to_string()))
            .collect()
    }

    fn code<T>(result: Result<T, Failure>) -> String {
        result.err().map_or("ok".into(), |failure| failure.code)
    }

    fn simulated() -> (Installer, Receiver<Event>) {
        simulated_with(Simulation::new(Duration::from_millis(1)))
    }

    fn simulated_with(simulation: Simulation) -> (Installer, Receiver<Event>) {
        let (sender, receiver) = async_channel::unbounded();
        (Installer::new(Box::new(simulation), sender), receiver)
    }

    /// Writes the secret and closes the channel, as a frontend does.
    fn send(installer: &mut Installer, kind: &str, secret: &[u8]) {
        let mut channel = UnixStream::from(installer.open_secret(kind).unwrap());
        channel.write_all(secret).unwrap();
    }

    /// Applies the installation's events until it ends.
    fn finish(installer: &mut Installer, events: &Receiver<Event>) {
        while ![AWAITING_ACKNOWLEDGEMENT, FAILED].contains(&installer.phase()) {
            installer.apply(events.recv_blocking().unwrap());
        }
    }

    fn planned() -> (Installer, Receiver<Event>) {
        let (mut installer, events) = simulated();
        installer
            .set_plan(&plan(&[("disk", GOOD_DISK), ("userName", "dev")]))
            .unwrap();
        (installer, events)
    }

    #[test]
    fn validates_plans() {
        let disks = disks::parse(LSBLK.as_bytes());
        let validate = |pairs: &[(&str, &str)]| code(validate_plan(&plan(pairs), &disks));
        assert_eq!(validate(&[("disk", "wwn-eui.01"), ("userName", "dev")]), "ok");
        assert_eq!(
            validate(&[("disk", "wwn-eui.01"), ("userName", "dev"), ("realName", "Dev Eloper")]),
            "ok"
        );
        assert_eq!(
            validate(&[("disk", "serial-S3"), ("userName", "dev")]),
            "disk-not-eligible"
        );
        for name in ["", "root", "Dev", "1dev", "dev user", "dev;reboot"] {
            assert_eq!(
                validate(&[("disk", "wwn-eui.01"), ("userName", name)]),
                "invalid-user-name"
            );
        }
        assert_eq!(
            validate(&[("disk", "wwn-eui.01"), ("userName", "dev"), ("realName", "a:b")]),
            "invalid-real-name"
        );

        let valid = validate_plan(&plan(&[("disk", "wwn-eui.01"), ("userName", "dev")]), &disks).unwrap();
        assert_eq!(valid.real_name, "dev");
        assert_eq!(valid.disk_size, 512110190592);
    }

    #[test]
    fn validates_settings() {
        let disks = disks::parse(LSBLK.as_bytes());
        let validate = |key, value| {
            code(validate_plan(
                &plan(&[("disk", "wwn-eui.01"), ("userName", "dev"), (key, value)]),
                &disks,
            ))
        };
        assert_eq!(validate("locale", "pl_PL.UTF-8"), "ok");
        assert_eq!(validate("keyboardLayout", "us(dvorak)"), "ok");
        assert_eq!(validate("timeZone", "America/Argentina/Buenos_Aires"), "ok");
        // Each ends up in a file or a path in /etc.
        assert_eq!(validate("locale", "en_US\nLC_ALL=x"), "invalid-setting");
        assert_eq!(validate("keyboardLayout", "us\nKEYMAP=x"), "invalid-setting");
        assert_eq!(validate("timeZone", "../../etc/shadow"), "invalid-setting");
        assert_eq!(validate("timeZone", "/etc/shadow"), "invalid-setting");
    }

    #[test]
    fn refuses_a_plan_without_secure_boot() {
        let mut simulation = Simulation::new(Duration::from_millis(1));
        simulation.secure_boot = "off".into();
        let (mut installer, _events) = simulated_with(simulation);
        assert_eq!(
            code(installer.set_plan(&plan(&[("disk", GOOD_DISK), ("userName", "dev")]))),
            "no-secure-boot"
        );
        send(&mut installer, "owner-password", b"secret");
        assert_eq!(code(installer.install(GOOD_DISK)), "not-confirmed");
        assert_eq!(installer.phase(), IDLE);
    }

    #[test]
    fn connects_to_networks() {
        let (mut installer, _events) = simulated();
        let connected = |installer: &Installer| {
            installer
                .networks()
                .into_iter()
                .find(|network| network.connected)
                .map(|network| network.ssid)
        };
        // Needs a password.
        assert_eq!(code(installer.connect_network("Simulated Home")), "connection-failed");
        assert_eq!(connected(&installer), None);
        send(&mut installer, "wifi-password", b"wrong");
        assert_eq!(code(installer.connect_network("Simulated Home")), "connection-failed");
        send(&mut installer, "wifi-password", b"right");
        installer.connect_network("Simulated Home").unwrap();
        assert_eq!(connected(&installer).as_deref(), Some("Simulated Home"));
        installer.connect_network("Simulated Café").unwrap(); // Open.
        assert_eq!(connected(&installer).as_deref(), Some("Simulated Café"));
    }

    #[test]
    fn a_wifi_password_is_not_an_owner_password() {
        let (mut installer, _events) = planned();
        send(&mut installer, "wifi-password", b"secret");
        assert_eq!(code(installer.install(GOOD_DISK)), "no-password");
        assert_eq!(installer.phase(), IDLE);
    }

    #[test]
    fn installs_with_password_from_pipe() {
        let (mut installer, events) = planned();
        send(&mut installer, "owner-password", b"secret");
        installer.install(GOOD_DISK).unwrap();
        finish(&mut installer, &events);
        assert_eq!(installer.phase(), AWAITING_ACKNOWLEDGEMENT);

        let mut key = String::new();
        UnixStream::from(installer.take_recovery_key().unwrap())
            .read_to_string(&mut key)
            .unwrap();
        assert!(key.starts_with("simulated-recovery-key"));

        // Not acknowledged yet.
        assert_eq!(code(installer.reboot()), "wrong-phase");
        installer.acknowledge().unwrap();
        assert_eq!(installer.phase(), COMPLETED);
        assert_eq!(code(installer.take_recovery_key()), "wrong-phase");
    }

    #[test]
    fn refuses_to_install_without_password() {
        let (mut installer, _events) = planned();
        assert_eq!(code(installer.install(GOOD_DISK)), "no-password");

        // A channel that is still open has not delivered the whole password.
        let mut open = UnixStream::from(installer.open_secret("owner-password").unwrap());
        open.write_all(b"half").unwrap();
        assert_eq!(code(installer.install(GOOD_DISK)), "no-password");
        assert_eq!(installer.phase(), IDLE);
    }

    #[test]
    fn refuses_unusable_passwords() {
        for password in [&b""[..], b"two\nlines", &[b'x'; 600]] {
            let (mut installer, _events) = planned();
            send(&mut installer, "owner-password", password);
            assert_eq!(code(installer.install(GOOD_DISK)), "no-password");
            assert_eq!(installer.phase(), IDLE);
        }
    }

    #[test]
    fn refuses_a_disk_that_was_not_planned() {
        let (mut installer, _events) = planned();
        send(&mut installer, "owner-password", b"secret");
        assert_eq!(code(installer.install("serial-SIM0002")), "not-confirmed");
    }

    #[test]
    fn a_new_plan_discards_the_password() {
        let (mut installer, _events) = planned();
        send(&mut installer, "owner-password", b"secret");
        installer
            .set_plan(&plan(&[("disk", GOOD_DISK), ("userName", "other")]))
            .unwrap();
        assert_eq!(code(installer.install(GOOD_DISK)), "no-password");
    }

    #[test]
    fn an_unused_channel_expires() {
        let (mut installer, _events) = planned();
        send(&mut installer, "owner-password", b"secret");
        installer.apply(Event::Expired(installer.channels));
        assert_eq!(code(installer.install(GOOD_DISK)), "no-password");
    }

    #[test]
    fn reports_failure_and_allows_a_new_plan() {
        let (mut installer, events) = simulated();
        installer
            .set_plan(&plan(&[("disk", GOOD_DISK), ("userName", "fail")]))
            .unwrap();
        send(&mut installer, "owner-password", b"secret");
        installer.install(GOOD_DISK).unwrap();
        finish(&mut installer, &events);
        assert_eq!(installer.phase(), FAILED);
        installer
            .set_plan(&plan(&[("disk", GOOD_DISK), ("userName", "dev")]))
            .unwrap();
        assert_eq!(installer.phase(), IDLE);
    }
}
