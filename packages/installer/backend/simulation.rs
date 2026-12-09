// An engine that touches nothing: fake disks and timed phases, for developing
// and testing the frontend (`installer-backend --simulate`).

use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread;
use std::time::Duration;

use async_channel::Sender;

use crate::command::{Failure, Secret, failure};
use crate::disks::Disk;
use crate::engine::*;

const PHASES: [&str; 6] = [
    VALIDATING,
    PREPARING,
    CREATING_STORAGE,
    INSTALLING_SYSTEM,
    CONFIGURING,
    VERIFYING,
];

pub struct Simulation {
    /// How long each phase takes.
    pub step: Duration,
    /// Empty, off, or setup for Setup Mode.
    pub secure_boot: String,
    connected: String, // SSID
    cancelled: Arc<AtomicBool>,
}

impl Simulation {
    pub fn new(step: Duration) -> Self {
        Simulation {
            step,
            secure_boot: String::new(),
            connected: String::new(),
            cancelled: Arc::default(),
        }
    }

    /// As the environment says: INSTALLER_SIMULATE_STEP_MS shortens the phases
    /// for tests; INSTALLER_SIMULATE_SECURE_BOOT turns Secure Boot off, or
    /// with setup puts the firmware in Setup Mode.
    pub fn from_env() -> Self {
        let step = std::env::var("INSTALLER_SIMULATE_STEP_MS")
            .ok()
            .and_then(|ms| ms.parse().ok())
            .unwrap_or(1500);
        Simulation {
            secure_boot: std::env::var("INSTALLER_SIMULATE_SECURE_BOOT").unwrap_or_default(),
            ..Simulation::new(Duration::from_millis(step))
        }
    }
}

impl Engine for Simulation {
    fn capabilities(&self) -> Capabilities {
        Capabilities {
            uefi: true,
            secure_boot: self.secure_boot.is_empty(),
            setup_mode: self.secure_boot == "setup",
            tpm2: true,
            locales: ["de_DE.UTF-8", "en_GB.UTF-8", "en_US.UTF-8", "pl_PL.UTF-8"]
                .map(String::from)
                .into(),
        }
    }

    fn disks(&self) -> Result<Vec<Disk>, Failure> {
        let gb = 1000 * 1000 * 1000;
        let disk = |id: &str, path: &str, model: &str, transport: &str, size, removable, reason| Disk {
            id: id.into(),
            path: path.into(),
            model: model.into(),
            transport: transport.into(),
            size,
            removable,
            reason,
        };
        Ok(vec![
            disk(
                "wwn-0x5000000000000001",
                "/dev/nvme0n1",
                "Simulated NVMe 512GB",
                "nvme",
                512 * gb,
                false,
                "",
            ),
            disk(
                "serial-SIM0002",
                "/dev/sda",
                "Simulated USB Disk",
                "usb",
                64 * gb,
                true,
                "",
            ),
            disk(
                "serial-SIM0003",
                "/dev/sdb",
                "Installer medium",
                "usb",
                32 * gb,
                true,
                "In use by the running system",
            ),
        ])
    }

    fn networks(&self) -> Vec<Network> {
        let network = |ssid: &str, strength, security: &str| Network {
            ssid: ssid.into(),
            strength,
            security: security.into(),
            connected: ssid == self.connected,
        };
        vec![
            network("Simulated Home", 90, "WPA3"),
            network("Simulated Home 5G", 60, "WPA3"),
            network("Simulated Café", 55, ""),
            network("Simulated Printer", 20, "WPA2"),
        ]
    }

    fn connect_network(&mut self, ssid: &str, password: &[u8]) -> Result<(), Failure> {
        // The password "wrong" exercises the error path.
        if password == b"wrong" {
            return Err(failure("connection-failed", "The password is not correct"));
        }
        let found = self
            .networks()
            .into_iter()
            .any(|n| n.ssid == ssid && n.security.is_empty() == password.is_empty());
        if !found {
            return Err(failure("connection-failed", format!("Could not connect to {ssid}")));
        }
        self.connected = ssid.into();
        Ok(())
    }

    fn install(&mut self, plan: &Plan, _password: &[u8], events: Sender<Event>) {
        let step = self.step;
        // A user named "fail" exercises the error path.
        let fail = plan.user_name == "fail";
        self.cancelled = Arc::new(AtomicBool::new(false));
        let cancelled = self.cancelled.clone();
        thread::spawn(move || {
            for (index, phase) in PHASES.iter().enumerate().skip(1) {
                thread::sleep(step);
                let event = if fail {
                    Event::Failed(failure("simulated", "Simulated failure"))
                } else if cancelled.load(Ordering::Relaxed) && index <= 2 {
                    // Only the first two phases can be cancelled, as on a real machine.
                    Event::Failed(failure("cancelled", "The installation was cancelled"))
                } else {
                    Event::Phase(phase)
                };
                let last = !matches!(event, Event::Phase(_));
                let _ = events.send_blocking(event);
                if last {
                    return;
                }
            }
            thread::sleep(step);
            let key = b"simulated-recovery-key-simulated-recovery-key-simulated-recovery-key";
            let _ = events.send_blocking(Event::Finished(Secret(key.to_vec())));
        });
    }

    fn cancel(&mut self) {
        self.cancelled.store(true, Ordering::Relaxed);
    }

    fn reboot(&mut self) {
        // The backend quits, once its reply is sent.
        thread::spawn(|| {
            thread::sleep(Duration::from_millis(100));
            std::process::exit(0);
        });
    }
}
