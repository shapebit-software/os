// What the D-Bus object needs from the machine. system::System works on real
// disks; simulation::Simulation fakes them for UI development and tests.

use async_channel::Sender;

use crate::command::{Failure, Secret, failure};
use crate::disks::Disk;

pub const IDLE: &str = "idle";
pub const VALIDATING: &str = "validating";
pub const PREPARING: &str = "preparing";
pub const CREATING_STORAGE: &str = "creating-storage";
pub const INSTALLING_SYSTEM: &str = "installing-system";
pub const CONFIGURING: &str = "configuring";
pub const VERIFYING: &str = "verifying";
pub const AWAITING_ACKNOWLEDGEMENT: &str = "awaiting-acknowledgement";
pub const COMPLETED: &str = "completed";
pub const FAILED: &str = "failed";

#[derive(Clone, Debug, Default)]
pub struct Capabilities {
    pub uefi: bool,
    pub secure_boot: bool,
    pub setup_mode: bool,
    pub tpm2: bool,
    /// The locales the installed system supports.
    pub locales: Vec<String>,
}

/// Checks that the machine can keep the disk's key in its TPM: UEFI, Secure
/// Boot on with the firmware's keys (not in Setup Mode), and a TPM 2.0.
/// Without Secure Boot, anything could start and ask the TPM for the key.
pub fn check_machine(machine: &Capabilities) -> Result<(), Failure> {
    if !machine.uefi {
        return Err(failure("no-uefi", "This machine did not start in UEFI mode"));
    }
    // Setup Mode has no keys, so Secure Boot is off in it too.
    if machine.setup_mode {
        return Err(failure(
            "setup-mode",
            "Secure Boot has no keys: the firmware is in Setup Mode",
        ));
    }
    if !machine.secure_boot {
        return Err(failure("no-secure-boot", "Secure Boot is off"));
    }
    if !machine.tpm2 {
        return Err(failure("no-tpm2", "This machine has no usable TPM 2.0"));
    }
    Ok(())
}

/// A Wi-Fi network in range.
#[derive(Clone, Debug)]
pub struct Network {
    pub ssid: String,
    pub strength: i32,    // 0 to 100
    pub security: String, // Empty if open.
    pub connected: bool,
}

#[derive(Clone, Debug, Default)]
pub struct Plan {
    pub disk: String,   // Disk::id
    pub disk_size: i64, // As reviewed; a different size is a different disk.
    pub user_name: String,
    pub real_name: String,
    pub home_size: u64, // 0: disks::default_home_size().
    // Settings of the installed system; empty leaves the image's default.
    pub locale: String,
    pub keyboard_layout: String, // XKB layout, with its variant in parentheses.
    pub time_zone: String,
}

/// What an installation reports, from its own thread.
pub enum Event {
    Phase(&'static str),
    Failed(Failure),
    Finished(Secret), // The recovery key.
    /// A secret channel's lifetime ended (Installer::open_secret).
    Expired(u64),
}

pub trait Engine: Send + Sync {
    fn capabilities(&self) -> Capabilities;
    fn disks(&self) -> Result<Vec<Disk>, Failure>;
    fn networks(&self) -> Vec<Network>;
    /// Returns once connected.
    fn connect_network(&mut self, ssid: &str, password: &[u8]) -> Result<(), Failure>;
    /// Starts the installation and returns; it reports to events.
    fn install(&mut self, plan: &Plan, password: &[u8], events: Sender<Event>);
    /// Stops an installation that has not yet touched the disk.
    fn cancel(&mut self);
    fn reboot(&mut self);
}

#[cfg(test)]
mod tests {
    use super::*;

    // Without Secure Boot, anything could start and ask the TPM for the key.
    #[test]
    fn needs_secure_boot_and_a_tpm() {
        let good = Capabilities {
            uefi: true,
            secure_boot: true,
            setup_mode: false,
            tpm2: true,
            locales: vec![],
        };
        let code = |machine: Capabilities| {
            check_machine(&machine)
                .err()
                .map_or("ok".into(), |failure| failure.code)
        };
        assert_eq!(code(good.clone()), "ok");
        assert_eq!(
            code(Capabilities {
                uefi: false,
                ..good.clone()
            }),
            "no-uefi"
        );
        assert_eq!(
            code(Capabilities {
                secure_boot: false,
                ..good.clone()
            }),
            "no-secure-boot"
        );
        assert_eq!(
            code(Capabilities {
                tpm2: false,
                ..good.clone()
            }),
            "no-tpm2"
        );
        // Setup Mode turns Secure Boot off; it says why.
        assert_eq!(
            code(Capabilities {
                secure_boot: false,
                setup_mode: true,
                ..good
            }),
            "setup-mode"
        );
    }
}
