// Disk discovery. A disk is identified by its WWN or serial number, never by
// its device name, which can change as storage is attached or rediscovered.

use serde_json::Value;

use crate::command::{Failure, failure, run};

#[derive(Clone, Debug, Default, PartialEq)]
pub struct Disk {
    pub id: String, // Empty if the disk reports neither a WWN nor a serial number.
    pub path: String,
    pub model: String,
    pub transport: String,
    pub size: i64,
    pub removable: bool,
    // Why the disk cannot be a target; empty if it can. The interface
    // translates it (ui/backend.cpp names each).
    pub reason: &'static str,
}

impl Disk {
    pub fn eligible(&self) -> bool {
        self.reason.is_empty()
    }
}

const GIB: i64 = 1024 * 1024 * 1024;

/// The smallest disk the system fits on.
pub const MINIMUM_SIZE: i64 = 16 * GIB;

/// What the machine always keeps in /var beside the homes, before metadata:
/// the extras (packages/extras), such as the assistant's and dictation's
/// models, which need about 8 GB as they install, those added later, the
/// journal, and caches (packages/extras/extra/test_extra.py checks that the
/// extras fit).
const STEADY_ROOM: i64 = 24 * GIB;

/// The reserve that the homes leave free on a file system of total bytes
/// whose system uses system bytes (packages/homes/README.md):
/// max(64 GiB, steady + surge), where steady is STEADY_ROOM plus 2% of the
/// disk (between 4 and 16 GiB) for metadata, and surge is room for two more
/// systems, at least 16 GiB: once a first update has run, the rollback's
/// system stays beside the booted one, and the next update stages a third.
pub fn reserve_size(total: i64, system: i64) -> i64 {
    let steady = STEADY_ROOM + (total / 50).clamp(4 * GIB, 16 * GIB);
    let surge = (2 * system).max(16 * GIB);
    (steady + surge).max(64 * GIB)
}

/// The first owner's home, unless the plan sets its size, on a file system of
/// total bytes with available bytes free once the system is installed. The
/// home takes the free space but for reserve_size(): systemd-homed claims the
/// home's full size each time it opens it, and fails if the disk cannot hold
/// it then. On a disk too small for the reserve, the home leaves as much
/// again as the system uses, so that an update fits, and half of the rest.
/// Fails if less than a GiB would be left.
pub fn default_home_size(total: i64, available: i64) -> Result<i64, Failure> {
    let system = total - available;
    let room = available - system;
    let home = room - (reserve_size(total, system) - system).min(room / 2);
    if home < GIB {
        return Err(failure(
            "no-space-for-home",
            "Too little disk space is left for the home",
        ));
    }
    Ok(home)
}

/// True if the device or anything on it is mounted or used as swap. This
/// covers the disk the installer booted from.
fn in_use(device: &Value) -> bool {
    let list = |key| device[key].as_array().into_iter().flatten();
    list("mountpoints").any(|mountpoint| !mountpoint.is_null()) || list("children").any(in_use)
}

/// The value as text, its runs of white space made one space.
fn text(device: &Value, key: &str) -> String {
    device[key]
        .as_str()
        .unwrap_or_default()
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

/// Parses `lsblk --json --bytes --output NAME,PATH,TYPE,SIZE,MODEL,SERIAL,WWN,TRAN,RO,RM,MOUNTPOINTS`.
pub fn parse(lsblk: &[u8]) -> Vec<Disk> {
    let devices: Value = serde_json::from_slice(lsblk).unwrap_or_default();
    let mut disks = Vec::new();
    for device in devices["blockdevices"].as_array().into_iter().flatten() {
        // zram and other RAM-backed devices are also of type "disk".
        if text(device, "type") != "disk" || text(device, "name").starts_with("zram") {
            continue;
        }
        let (wwn, serial) = (text(device, "wwn"), text(device, "serial"));
        let id = if !wwn.is_empty() {
            format!("wwn-{wwn}")
        } else if !serial.is_empty() {
            format!("serial-{serial}")
        } else {
            String::new()
        };
        let size = device["size"].as_i64().unwrap_or_default();
        let reason = if in_use(device) {
            "In use by the running system"
        } else if device["ro"].as_bool().unwrap_or_default() {
            "Read-only"
        } else if id.is_empty() {
            "Reports no serial number"
        } else if size < MINIMUM_SIZE {
            "Smaller than 16 GiB"
        } else {
            ""
        };
        disks.push(Disk {
            id,
            path: text(device, "path"),
            model: text(device, "model"),
            transport: text(device, "tran"),
            size,
            removable: device["rm"].as_bool().unwrap_or_default(),
            reason,
        });
    }
    disks
}

/// The disks of this machine.
pub fn list() -> Result<Vec<Disk>, Failure> {
    let output = "NAME,PATH,TYPE,SIZE,MODEL,SERIAL,WWN,TRAN,RO,RM,MOUNTPOINTS";
    Ok(parse(&run(&["lsblk", "--json", "--bytes", "--output", output])?))
}

/// The eligible disk with this id: fails if there is none, or more than one.
pub fn resolve(disks: &[Disk], id: &str) -> Result<Disk, Failure> {
    let matches: Vec<&Disk> = disks.iter().filter(|disk| !id.is_empty() && disk.id == id).collect();
    match matches[..] {
        [] => Err(failure("disk-not-found", "The selected disk is no longer attached")),
        [disk] if !disk.eligible() => Err(failure("disk-not-eligible", disk.reason)),
        [disk] => Ok(disk.clone()),
        _ => Err(failure(
            "disk-ambiguous",
            "More than one disk has the selected identity",
        )),
    }
}

#[cfg(test)]
pub mod tests {
    use super::*;

    pub const LSBLK: &str = r#"{"blockdevices": [
  {"name":"nvme0n1","path":"/dev/nvme0n1","type":"disk","size":512110190592,"model":"Good  Disk ","serial":"S1","wwn":"eui.01","tran":"nvme","ro":false,"rm":false,"mountpoints":[null],
   "children":[{"name":"nvme0n1p1","path":"/dev/nvme0n1p1","type":"part","size":1,"mountpoints":[null]}]},
  {"name":"sda","path":"/dev/sda","type":"disk","size":64000000000,"model":"Medium","serial":"S2","wwn":null,"tran":"usb","ro":false,"rm":true,"mountpoints":[null],
   "children":[{"name":"sda2","path":"/dev/sda2","type":"part","size":1,"mountpoints":["/sysroot","/var"]}]},
  {"name":"sdb","path":"/dev/sdb","type":"disk","size":8000000000,"model":"Small","serial":"S3","wwn":null,"tran":"usb","ro":false,"rm":true,"mountpoints":[null]},
  {"name":"sdc","path":"/dev/sdc","type":"disk","size":64000000000,"model":"Anonymous","serial":null,"wwn":null,"tran":"usb","ro":false,"rm":true,"mountpoints":[null]},
  {"name":"sdd","path":"/dev/sdd","type":"disk","size":64000000000,"model":"Locked","serial":"S5","wwn":null,"tran":"sata","ro":true,"rm":false,"mountpoints":[null]},
  {"name":"zram0","path":"/dev/zram0","type":"disk","size":4000000000,"model":null,"serial":null,"wwn":null,"tran":null,"ro":false,"rm":false,"mountpoints":["[SWAP]"]},
  {"name":"sr0","path":"/dev/sr0","type":"rom","size":1,"model":"CD","serial":"S7","wwn":null,"tran":"sata","ro":false,"rm":true,"mountpoints":[null]}
]}"#;

    fn code<T>(result: Result<T, Failure>) -> String {
        result.err().map_or("ok".into(), |failure| failure.code)
    }

    #[test]
    fn lists_only_disks() {
        let paths: Vec<String> = parse(LSBLK.as_bytes()).into_iter().map(|disk| disk.path).collect();
        assert_eq!(paths, ["/dev/nvme0n1", "/dev/sda", "/dev/sdb", "/dev/sdc", "/dev/sdd"]);
    }

    #[test]
    fn home_leaves_the_reserve() {
        // max(64 GiB, steady + surge): steady is 24 GiB plus 2% of the disk,
        // between 4 and 16; surge is two systems, at least 16 GiB.
        assert_eq!(reserve_size(256 * GIB, 6 * GIB), 64 * GIB);
        assert_eq!(reserve_size(1024 * GIB, 10 * GIB), 64 * GIB);
        assert_eq!(reserve_size(2048 * GIB, 10 * GIB), 64 * GIB);
        assert_eq!(reserve_size(2048 * GIB, 20 * GIB), 80 * GIB);

        // The home has all but the reserve.
        assert_eq!(default_home_size(256 * GIB, 250 * GIB), Ok(186 * GIB));
        assert_eq!(default_home_size(2048 * GIB, 2028 * GIB), Ok(1948 * GIB));
        // 20 GiB, of which the system uses 6: of the 8 beside an update's
        // room, half stays free.
        assert_eq!(default_home_size(20 * GIB, 14 * GIB), Ok(4 * GIB));
        // The smallest disk allowed still gets a home.
        assert!(default_home_size(MINIMUM_SIZE, MINIMUM_SIZE - 6 * GIB).unwrap() >= GIB);
        assert_eq!(default_home_size(14 * GIB, 8 * GIB), Ok(GIB));
        assert_eq!(
            code(default_home_size(14 * GIB, 8 * GIB - GIB / 4)),
            "no-space-for-home"
        );
    }

    #[test]
    fn identifies_disks_by_wwn_or_serial() {
        let disks = parse(LSBLK.as_bytes());
        assert_eq!(disks[0].id, "wwn-eui.01");
        assert_eq!(disks[0].model, "Good Disk");
        assert_eq!(disks[1].id, "serial-S2");
        assert_eq!(disks[3].id, "");
    }

    #[test]
    fn refuses_unsuitable_disks() {
        let disks = parse(LSBLK.as_bytes());
        assert!(disks[0].eligible());
        assert_eq!(disks[1].reason, "In use by the running system");
        assert_eq!(disks[2].reason, "Smaller than 16 GiB");
        assert_eq!(disks[3].reason, "Reports no serial number");
        assert_eq!(disks[4].reason, "Read-only");
    }

    #[test]
    fn resolves_only_an_eligible_unique_disk() {
        let mut disks = parse(LSBLK.as_bytes());
        assert_eq!(resolve(&disks, "wwn-eui.01").unwrap().path, "/dev/nvme0n1");
        assert_eq!(code(resolve(&disks, "wwn-missing")), "disk-not-found");
        assert_eq!(code(resolve(&disks, "")), "disk-not-found");
        assert_eq!(code(resolve(&disks, "serial-S2")), "disk-not-eligible");
        disks.push(disks[0].clone());
        assert_eq!(code(resolve(&disks, "wwn-eui.01")), "disk-ambiguous");
    }
}
