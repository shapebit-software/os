// The real engine: installs to a disk of this machine. The steps run in a
// thread of their own, one tool after another, so the D-Bus object stays
// responsive.

use std::fs::{self, File, OpenOptions};
use std::io::{Read, Write};
use std::os::unix::fs::OpenOptionsExt;
use std::path::Path;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread;

use async_channel::Sender;
use serde_json::{Value, json};

use crate::command::{Failure, Secret, failure, run, run_with, succeeds, text};
use crate::disks::{self, Disk};
use crate::engine::*;

// Written when the installer medium is built: what to install and where the
// installed system updates from.
const CONFIGURATION: &str = "/usr/share/installer/installer.conf";
// Copied into the installed system's /etc, if present.
const TARGET_ETC: &str = "/usr/share/installer/target-etc";
// Signs the PCR 11 values that every ShapeBit UKI carries; from the booted UKI.
const PCR_PUBLIC_KEY: &str = "/run/systemd/tpm2-pcr-public-key.pem";
// The policy reference of the signatures valid only in the initrd, which the
// TPM2 slot requires (images/seal/Containerfile).
const PCR_POLICY_REF: &str = "initrd";

const CONSOLE_KEYMAPS: &str = "/usr/lib/kbd/keymaps/xkb/";
const ZONE_INFO: &str = "/usr/share/zoneinfo/";

const INSTALL_KEY: &str = "/run/shapebit/installer/key";
const TOP: &str = "/run/shapebit/installer/top";
const TARGET: &str = "/run/shapebit/installer/target";
const MAPPER_NAME: &str = "install-root";
const MAPPER: &str = "/dev/mapper/install-root";
const MACHINE_ID_FILE: &str = "/run/shapebit/installer/machine-id";
const HOMED_STATE: &str = "/var/lib/systemd/home";
const HOMES: &str = "/var/home";
// A runtime drop-in that points this system's systemd-homed at the target.
const HOMED_DROP_IN: &str = "/run/systemd/system/systemd-homed.service.d/50-installer.conf";
const SUBVOLUMES: [&str; 4] = ["@base", "@machine", "@people", "@recovery"];

#[derive(Default)]
pub struct System {
    cancelled: Arc<AtomicBool>,
}

impl Engine for System {
    fn capabilities(&self) -> Capabilities {
        // The medium carries the system it installs, so its locales are the
        // target's; without a list, the frontend offers no choice and the
        // image's default stays.
        let locales = run(&["localectl", "list-locales"]).map(text).unwrap_or_default();
        Capabilities {
            uefi: Path::new("/sys/firmware/efi").is_dir(),
            secure_boot: efi_flag("SecureBoot"),
            setup_mode: efi_flag("SetupMode"),
            tpm2: fs::read_to_string("/sys/class/tpm/tpm0/tpm_version_major").is_ok_and(|major| major.trim() == "2"),
            // "C" is not a language to choose.
            locales: locales
                .lines()
                .filter(|locale| !locale.starts_with("C."))
                .map(String::from)
                .collect(),
        }
    }

    fn disks(&self) -> Result<Vec<Disk>, Failure> {
        disks::list()
    }

    // Wi-Fi is not implemented yet: no networks, so the frontend offers none.
    fn networks(&self) -> Vec<Network> {
        Vec::new()
    }

    fn connect_network(&mut self, _ssid: &str, _password: &[u8]) -> Result<(), Failure> {
        Err(failure("not-supported", "Wi-Fi is not supported yet"))
    }

    fn install(&mut self, plan: &Plan, password: &[u8], events: Sender<Event>) {
        self.cancelled = Arc::new(AtomicBool::new(false));
        let mut installation = Installation {
            machine: self.capabilities(),
            cancelled: self.cancelled.clone(),
            plan: plan.clone(),
            password: Secret(password.to_vec()),
            events: Some(events),
            ..Installation::default()
        };
        thread::spawn(move || installation.perform());
    }

    fn cancel(&mut self) {
        self.cancelled.store(true, Ordering::Relaxed);
    }

    fn reboot(&mut self) {
        succeeds(&["systemctl", "reboot"], b"");
    }
}

/// True if the EFI variable's value, after its 4 attribute bytes, is 1.
fn efi_flag(name: &str) -> bool {
    let path = format!("/sys/firmware/efi/efivars/{name}-8be4df61-93ca-11d2-aa0d-00e098032b8c");
    fs::read(path).is_ok_and(|value| value.get(4) == Some(&1))
}

fn write(path: &str, content: &[u8], append: bool) -> Result<(), Failure> {
    OpenOptions::new()
        .create(true)
        .write(true)
        .append(append)
        .truncate(!append)
        .open(path)
        .and_then(|mut file| file.write_all(content))
        .map_err(|_| failure("write-failed", format!("Could not write {path}")))
}

fn make_dirs(path: &str) -> Result<(), Failure> {
    fs::create_dir_all(path).map_err(|_| failure("write-failed", format!("Could not create {path}")))
}

/// The value of key in [section] of an INI file.
fn ini(content: &str, section: &str, key: &str) -> Option<String> {
    let mut current = "";
    for line in content.lines().map(str::trim) {
        if let Some(name) = line.strip_prefix('[').and_then(|line| line.strip_suffix(']')) {
            current = name;
        } else if let Some((name, value)) = line.split_once('=')
            && current == section
            && name.trim() == key
        {
            return Some(value.trim().to_string());
        }
    }
    None
}

/// True if a file below folder ends in suffix.
fn has_file(folder: &Path, suffix: &str) -> bool {
    fs::read_dir(folder).into_iter().flatten().flatten().any(|entry| {
        let path = entry.path();
        if path.is_dir() {
            has_file(&path, suffix)
        } else {
            path.to_string_lossy().ends_with(suffix)
        }
    })
}

/// The size and the free space of the file system at path.
fn space(path: &str) -> Result<(i64, i64), Failure> {
    let name = std::ffi::CString::new(path).expect("no NUL");
    let mut stat: libc::statvfs = unsafe { std::mem::zeroed() };
    if unsafe { libc::statvfs(name.as_ptr(), &mut stat) } != 0 {
        return Err(failure("no-space-for-home", format!("Could not measure {path}")));
    }
    let block = stat.f_frsize as i64;
    Ok((stat.f_blocks as i64 * block, stat.f_bavail as i64 * block))
}

#[derive(Default)]
struct Installation {
    machine: Capabilities,
    cancelled: Arc<AtomicBool>,
    plan: Plan,
    password: Secret,
    events: Option<Sender<Event>>,
    recovery_key: Secret,
    machine_id: String,
    source: String,
    update_ref: String,
    disk: String,
    esp: String,
    luks: String,
    homed_redirected: bool,
}

impl Installation {
    fn report(&self, event: Event) {
        if let Some(events) = &self.events {
            let _ = events.send_blocking(event);
        }
    }

    fn perform(&mut self) {
        let result = self.steps();
        self.clean_up();
        match result {
            Ok(()) => {
                let key = std::mem::take(&mut self.recovery_key);
                self.report(Event::Finished(key))
            }
            Err(failure) => self.report(Event::Failed(failure)),
        }
    }

    fn steps(&mut self) -> Result<(), Failure> {
        self.validate()?;
        self.report(Event::Phase(PREPARING));
        self.prepare()?;
        // The last moment before the disk changes: Cancel still applies, and
        // the reviewed identity must still name the same device.
        if self.cancelled.load(Ordering::Relaxed) {
            return Err(failure("cancelled", "The installation was cancelled"));
        }
        self.resolve()?;
        self.report(Event::Phase(CREATING_STORAGE));
        self.create_storage()?;
        self.report(Event::Phase(INSTALLING_SYSTEM));
        self.install_system()?;
        self.report(Event::Phase(CONFIGURING));
        self.configure()?;
        self.report(Event::Phase(VERIFYING));
        self.verify()
    }

    fn resolve(&mut self) -> Result<(), Failure> {
        let disk = disks::resolve(&disks::list()?, &self.plan.disk)?;
        if disk.size != self.plan.disk_size {
            return Err(failure(
                "disk-changed",
                "The selected disk changed since it was reviewed",
            ));
        }
        self.disk = disk.path;
        Ok(())
    }

    fn validate(&mut self) -> Result<(), Failure> {
        // Again, as the firmware may have changed since the plan was set.
        check_machine(&self.machine)?;
        if !Path::new(PCR_PUBLIC_KEY).exists() {
            return Err(failure("no-pcr-key", "The medium has no PCR public key"));
        }
        self.resolve()?;
        let configuration = fs::read_to_string(CONFIGURATION).unwrap_or_default();
        self.source = ini(&configuration, "Payload", "Source").unwrap_or_default();
        self.update_ref = ini(&configuration, "Payload", "UpdateRef").unwrap_or_default();
        if self.source.is_empty() || self.update_ref.is_empty() {
            return Err(failure(
                "no-payload",
                format!("{CONFIGURATION} names no system to install"),
            ));
        }
        // The medium carries the system it installs, so its zones are the target's.
        if !self.plan.time_zone.is_empty() && !Path::new(&format!("{ZONE_INFO}{}", self.plan.time_zone)).exists() {
            return Err(failure("invalid-setting", "Unknown time zone"));
        }
        Ok(())
    }

    fn prepare(&mut self) -> Result<(), Failure> {
        // A random installation key opens the volume during the install; the
        // TPM and the recovery key replace it. /run is memory, never the disk.
        make_dirs(TOP)?;
        make_dirs(TARGET)?;
        let mut key = Secret(vec![0; 64]);
        let _ = fs::remove_file(INSTALL_KEY);
        File::open("/dev/urandom")
            .and_then(|mut random| random.read_exact(&mut key.0))
            .and_then(|()| {
                OpenOptions::new()
                    .write(true)
                    .create_new(true)
                    .mode(0o600)
                    .open(INSTALL_KEY)
            })
            .and_then(|mut file| file.write_all(&key.0))
            .map_err(|_| failure("write-failed", "Could not write the installation key"))
    }

    fn create_storage(&mut self) -> Result<(), Failure> {
        // GPT: EFI System Partition and the LUKS2 volume, typed as the x86-64
        // root partition so that systemd finds and unlocks it by itself.
        let disk = self.disk.as_str();
        let table = "size=1GiB, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name=esp\n\
                     type=4F68BCE3-E8CD-4DB1-96E7-FBCAF984B709, name=shapebit\n";
        let sfdisk = [
            "sfdisk",
            "--quiet",
            "--wipe",
            "always",
            "--wipe-partitions",
            "always",
            "--label",
            "gpt",
            disk,
        ];
        run_with(&sfdisk, table.as_bytes(), &[])?;
        run(&["udevadm", "settle"])?;
        // The kernel puts "p" before the partition number if the disk name ends in a digit.
        let prefix = if disk.ends_with(|c: char| c.is_ascii_digit()) {
            format!("{disk}p")
        } else {
            disk.to_string()
        };
        self.esp = format!("{prefix}1");
        self.luks = format!("{prefix}2");
        let (esp, luks) = (self.esp.as_str(), self.luks.as_str());

        run(&["mkfs.vfat", "-F", "32", "-n", "ESP", esp])?;
        let format = [
            "--batch-mode",
            "--type",
            "luks2",
            "--label",
            "shapebit",
            "--key-file",
            INSTALL_KEY,
            luks,
        ];
        run(&[&["cryptsetup", "luksFormat"][..], &format].concat())?;
        run(&["cryptsetup", "open", "--key-file", INSTALL_KEY, luks, MAPPER_NAME])?;
        run(&["mkfs.btrfs", "-q", "-L", "shapebit", MAPPER])?;

        run(&["mount", MAPPER, TOP])?;
        for subvolume in SUBVOLUMES {
            run(&["btrfs", "-q", "subvolume", "create", &format!("{TOP}/{subvolume}")])?;
        }
        run(&["mount", "-o", "subvol=@base", MAPPER, TARGET])?;
        let boot = format!("{TARGET}/boot");
        make_dirs(&boot)?;
        run(&["mount", esp, &boot])?;
        Ok(())
    }

    fn install_system(&mut self) -> Result<(), Failure> {
        run(&[
            "bootc",
            "install",
            "to-filesystem",
            "--composefs-backend",
            "--bootloader",
            "systemd",
            "--generic-image",
            "--skip-finalize",
            "--source-imgref",
            &self.source,
            "--target-imgref",
            &self.update_ref,
            "--skip-fetch-check",
            TARGET,
        ])?;
        let boot = format!("{TARGET}/boot");
        // Shim first, so that the firmware's factory keys start the system.
        run(&["/usr/libexec/shapebit/esp-shim", &boot])?;
        // The recovery image's boot entry, which the medium carries as the
        // payload does: a computer that never starts can still reach it.
        run(&["/usr/libexec/shapebit/recovery-entry", &boot])?;

        // @machine holds /var and @people holds /home (/var/home). bootc filled
        // the stateroot's /var; move it into @machine, then mount both from
        // the deployment's /etc/fstab.
        let stateroot = format!("{TARGET}/state/os/default/var");
        run(&["cp", "-a", &format!("{stateroot}/."), &format!("{TOP}/@machine/")])?;
        run(&["find", &stateroot, "-mindepth", "1", "-delete"])?;

        let deployments: Vec<_> = fs::read_dir(format!("{TARGET}/state/deploy"))
            .into_iter()
            .flatten()
            .flatten()
            .filter(|entry| entry.path().is_dir())
            .collect();
        let [deployment] = &deployments[..] else {
            return Err(failure("no-deployment", "Expected one installed deployment"));
        };
        let etc = format!("{}/etc", deployment.path().display());
        let uuid = text(run(&["blkid", "-s", "UUID", "-o", "value", MAPPER])?);
        let fstab = format!(
            "UUID={uuid} /var      btrfs subvol=@machine 0 0\n\
             UUID={uuid} /var/home btrfs subvol=@people  0 0\n"
        );
        write(&format!("{etc}/fstab"), fstab.as_bytes(), true)?;
        // The machine gets its ID now, not on its first boot: systemd-homed
        // binds the first owner's record to it (see create_owner).
        self.machine_id = text(run(&["systemd-id128", "new"])?);
        write(
            &format!("{etc}/machine-id"),
            format!("{}\n", self.machine_id).as_bytes(),
            false,
        )?;
        self.write_settings(&etc)?;
        // Without -a, the copies get the labels of /etc, not of /usr/share.
        if Path::new(TARGET_ETC).is_dir() {
            run(&["cp", "-r", &format!("{TARGET_ETC}/."), &format!("{etc}/")])?;
        }
        for mountpoint in [boot.as_str(), TARGET] {
            run(&["fstrim", "--quiet-unsupported", mountpoint])?;
        }
        Ok(())
    }

    /// The locale, keyboard layout, and time zone the user chose, in the files
    /// systemd reads them from. validate_plan restricted their characters.
    fn write_settings(&self, etc: &str) -> Result<(), Failure> {
        let plan = &self.plan;
        if !plan.locale.is_empty() {
            write(
                &format!("{etc}/locale.conf"),
                format!("LANG={}\n", plan.locale).as_bytes(),
                false,
            )?;
        }
        if !plan.keyboard_layout.is_empty() {
            // systemd-localed keeps the XKB layout here too.
            let (layout, variant) = plan
                .keyboard_layout
                .split_once('(')
                .unwrap_or((&plan.keyboard_layout, ""));
            let variant = variant.trim_end_matches(')');
            let mut content = format!("XKBLAYOUT={layout}\n");
            if !variant.is_empty() {
                content += &format!("XKBVARIANT={variant}\n");
            }
            // The console gets the same layout, so that the password typed
            // here signs in there: kbd ships console keymaps converted from
            // XKB, named "layout" or "layout-variant". The medium carries the
            // system it installs, so its keymaps are the target's.
            let keymap = if variant.is_empty() {
                layout.to_string()
            } else {
                format!("{layout}-{variant}")
            };
            if Path::new(&format!("{CONSOLE_KEYMAPS}{keymap}.map.gz")).exists() {
                content += &format!("KEYMAP={keymap}\n");
            }
            write(&format!("{etc}/vconsole.conf"), content.as_bytes(), true)?;
        }
        if !plan.time_zone.is_empty() {
            let link = format!("{etc}/localtime");
            let _ = fs::remove_file(&link);
            std::os::unix::fs::symlink(format!("..{ZONE_INFO}{}", plan.time_zone), &link)
                .map_err(|_| failure("write-failed", format!("Could not write {link}")))?;
        }
        Ok(())
    }

    fn configure(&mut self) -> Result<(), Failure> {
        let unlock = format!("--unlock-key-file={INSTALL_KEY}");
        let luks = self.luks.as_str();
        let mut key = Secret(run(&["systemd-cryptenroll", &unlock, "--recovery-key", luks])?);
        self.recovery_key = Secret(text(std::mem::take(&mut key.0)).into_bytes());
        // The TPM2 slot is bound to PCR 7 (the Secure Boot policy) and to
        // PCR 11 values (the UKI) signed for the initrd alone, so that only
        // the initrd unseals it; it replaces the installation key.
        run(&[
            "systemd-cryptenroll",
            &unlock,
            "--tpm2-device=auto",
            "--tpm2-pcrs=7",
            &format!("--tpm2-public-key={PCR_PUBLIC_KEY}"),
            "--tpm2-public-key-pcrs=11",
            &format!("--tpm2-public-key-policyref={PCR_POLICY_REF}"),
            "--wipe-slot=0",
            luks,
        ])?;
        let _ = fs::remove_file(INSTALL_KEY);
        self.create_owner()
    }

    /// systemd-homed creates the first owner directly on the target. For the
    /// duration, a drop-in gives this system's systemd-homed a private view:
    /// the target's home storage, homed state, and machine ID in place of its
    /// own. The home image, the user record, and the key that signs it land
    /// where the installed system looks for them, and the record is bound to
    /// the installed system's machine ID, so it is that system's own user.
    fn create_owner(&mut self) -> Result<(), Failure> {
        let people = format!("{TOP}/@people");
        let state = format!("{TOP}/@machine/lib/systemd/home");
        make_dirs(&state)?;
        write(MACHINE_ID_FILE, format!("{}\n", self.machine_id).as_bytes(), false)?;
        // New files get their SELinux labels from these directories.
        run(&["chcon", &format!("--reference={HOMES}"), &people])?;
        run(&["chcon", &format!("--reference={HOMED_STATE}"), &state])?;
        run(&["chcon", "--reference=/etc/machine-id", MACHINE_ID_FILE])?;

        make_dirs(
            Path::new(HOMED_DROP_IN)
                .parent()
                .and_then(Path::to_str)
                .expect("a folder"),
        )?;
        let drop_in = format!(
            "[Service]\nBindPaths={people}:{HOMES} {state}:{HOMED_STATE}\nBindReadOnlyPaths={MACHINE_ID_FILE}:/etc/machine-id\n"
        );
        write(HOMED_DROP_IN, drop_in.as_bytes(), false)?;
        self.homed_redirected = true;
        restart_homed()?;

        // The home keeps the size it gets here: systemd-homed's rebalancing
        // would grow it into the room left for updates (see
        // disks::default_home_size). Both settings go in the record itself,
        // which every machine reads: homectl's --disk-size binds the size to
        // the machine ID that homectl sees, the medium's, so the installed
        // system ignored it and let systemd-homed grow the home over the disk.
        let home_size = match self.plan.home_size {
            0 => {
                let (total, available) = space(TOP)?;
                disks::default_home_size(total, available)? as u64
            }
            size => size,
        };
        let identity = json!({"diskSize": home_size, "rebalanceWeight": false}).to_string();
        // homectl reads the new password from its environment, not its arguments.
        let password = String::from_utf8_lossy(&self.password.0).into_owned();
        let real_name = format!("--real-name={}", self.plan.real_name);
        let create = [
            "homectl",
            "create",
            &self.plan.user_name,
            "--identity=-",
            &real_name,
            "--member-of=wheel",
        ];
        let created = run_with(&create, identity.as_bytes(), &[("NEWPASSWORD", &password)]);
        drop(Secret(password.into_bytes()));
        created?;
        self.restore_homed()
    }

    fn restore_homed(&mut self) -> Result<(), Failure> {
        if !self.homed_redirected {
            return Ok(());
        }
        self.homed_redirected = false;
        let _ = fs::remove_file(HOMED_DROP_IN);
        restart_homed()
    }

    fn verify(&self) -> Result<(), Failure> {
        let require = |condition: bool, what: &str| {
            if condition {
                Ok(())
            } else {
                Err(failure("verification-failed", format!("Verification failed: {what}")))
            }
        };
        let luks = self.luks.as_str();
        let dump = run(&["cryptsetup", "luksDump", "--dump-json-metadata", luks])?;
        let metadata: Value = serde_json::from_slice(&dump).unwrap_or_default();
        let tokens: Vec<&Value> = metadata["tokens"]
            .as_object()
            .into_iter()
            .flat_map(|tokens| tokens.values())
            .collect();
        let mut types: Vec<&str> = tokens.iter().filter_map(|token| token["type"].as_str()).collect();
        types.sort();
        require(
            types == ["systemd-recovery", "systemd-tpm2"],
            "the volume has exactly a TPM2 and a recovery token",
        )?;
        require(
            metadata["keyslots"].as_object().is_some_and(|slots| slots.len() == 2),
            "the volume has exactly two key slots",
        )?;
        // This only tries to unlock; it changes no key slot. Without the
        // token plugins, as the TPM2 one would unlock the volume first,
        // whatever key is given.
        let test = [
            "cryptsetup",
            "open",
            "--test-passphrase",
            "--disable-external-tokens",
            "--key-file=-",
            luks,
        ];
        require(
            succeeds(&test, &self.recovery_key.0),
            "the recovery key unlocks the volume",
        )?;
        // The TPM unseals the key only in the initrd, so this checks what the
        // slot is bound to; the first boot unlocks with it.
        let tpm2 = tokens
            .iter()
            .find(|token| token["type"] == "systemd-tpm2")
            .copied()
            .cloned()
            .unwrap_or_default();
        let key = fs::read(PCR_PUBLIC_KEY).unwrap_or_default();
        let encoded = run_with(&["base64", "--wrap=0"], &key, &[]).map(text)?;
        require(
            !key.is_empty()
                && tpm2["tpm2_pubkey"] == encoded.as_str()
                && tpm2["tpm2_pubkey_ref"] == PCR_POLICY_REF
                && tpm2["tpm2-pcrs"] == json!([7])
                && tpm2["tpm2_pubkey_pcrs"] == json!([11]),
            "the TPM2 slot is bound to PCR 7 and to the release's signed PCR 11, for the initrd",
        )?;

        let boot = Path::new(TARGET).join("boot");
        // bootc keeps its UKIs in a directory of their own below EFI/Linux.
        require(
            has_file(&boot.join("EFI/Linux"), ".efi"),
            "a UKI is on the EFI System Partition",
        )?;
        require(
            has_file(&boot.join("loader/entries"), ".conf"),
            "a boot entry is on the EFI System Partition",
        )?;
        require(
            boot.join("EFI/BOOT/BOOTX64.EFI").exists(),
            "systemd-boot is on the EFI System Partition",
        )?;
        for subvolume in SUBVOLUMES {
            let shown = succeeds(&["btrfs", "subvolume", "show", &format!("{TOP}/{subvolume}")], b"");
            require(shown, &format!("subvolume {subvolume} exists"))?;
        }
        let user = &self.plan.user_name;
        require(
            Path::new(&format!("{TOP}/@people/{user}.home")).exists()
                && Path::new(&format!("{TOP}/@machine/lib/systemd/home/{user}.identity")).exists(),
            "the first owner and their home exist",
        )?;
        run(&["sync"])?;
        Ok(())
    }

    /// Leaves nothing of the target mounted or unlocked, whether or not the
    /// installation succeeded.
    fn clean_up(&mut self) {
        // Best effort: the installation's own result is what gets reported.
        let _ = self.restore_homed();
        let _ = fs::remove_file(MACHINE_ID_FILE);
        let _ = fs::remove_file(INSTALL_KEY);
        succeeds(&["umount", "-R", TARGET], b"");
        succeeds(&["umount", TOP], b"");
        succeeds(&["cryptsetup", "close", MAPPER_NAME], b"");
    }
}

fn restart_homed() -> Result<(), Failure> {
    run(&["systemctl", "daemon-reload"])?;
    run(&["systemctl", "restart", "systemd-homed.service"])?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_payload_from_the_configuration() {
        let configuration = "[Payload]\nSource=oci:/usr/share/installer/image\nUpdateRef=ghcr.io/x/desktop:stable\n";
        assert_eq!(
            ini(configuration, "Payload", "Source").as_deref(),
            Some("oci:/usr/share/installer/image")
        );
        assert_eq!(
            ini(configuration, "Payload", "UpdateRef").as_deref(),
            Some("ghcr.io/x/desktop:stable")
        );
        assert_eq!(ini(configuration, "Other", "Source"), None);
    }
}
