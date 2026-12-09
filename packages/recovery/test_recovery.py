"""The recovery image as installed: on the ESP, the image the release
carries, with no PCR signature and an SBAT generation; started once, its
menu opens the disk with the recovery key, typed as a person types it, logs
that in @recovery, and restarts into the release."""

import json
import re
import time

import pytest

pytestmark = pytest.mark.system_installed

ESP = "/run/recovery-test/esp"
LOG = "/run/recovery-test/log"


# A UKI's sections, by name, as text, read on the machine: the names of
# Python's struct-unpacked PE section table, with the small sections' text.
SECTIONS = """
import json, struct, sys
data = open(sys.argv[1], "rb").read()
pe = struct.unpack_from("<I", data, 0x3C)[0]
count, optional = struct.unpack_from("<H12xH", data, pe + 6)
table, found = pe + 24 + optional, {}
for n in range(count):
    name = data[table + 40 * n:table + 40 * n + 8].rstrip(b"\\0").decode()
    size, _, _, offset = struct.unpack_from("<IIII", data, table + 40 * n + 8)
    found[name] = data[offset:offset + size].decode("latin-1") if size < 65536 else ""
print(json.dumps(found))
"""


def sections(machine, path):
    return json.loads(machine.run(f"python3 - {path}", input=SECTIONS))


@pytest.fixture
def esp(machine):
    machine.run(f"mkdir -p {ESP} && mount /dev/disk/by-partlabel/esp {ESP}")
    yield ESP
    machine.run(f"umount {ESP}")


def test_the_esp_holds_the_recovery_image_the_release_carries(machine, esp):
    machine.run(f"cmp /usr/lib/recovery/recovery.efi {esp}/EFI/Linux/recovery.efi")
    found = sections(machine, "/usr/lib/recovery/recovery.efi")
    assert {".linux", ".initrd", ".pcrpkey"} <= found.keys()
    assert ".pcrsig" not in found, "the TPM must never open the disk in the recovery image"
    assert "\nshapebit-recovery,1," in found[".sbat"]
    assert "rd.systemd.unit=recovery.target" in found[".cmdline"]


def test_the_release_names_an_sbat_generation(machine, esp):
    [uki] = machine.run(f"ls {esp}/EFI/Linux/bootc/").split()
    assert "\nshapebit-uki,1," in sections(machine, f"{esp}/EFI/Linux/bootc/{uki}")[".sbat"]


def keys(text):
    """QEMU's sendkey names for TEXT, then Enter."""
    return [{"-": "minus"}.get(char, char) for char in text] + ["ret"]


def test_the_menu_opens_the_disk_with_the_recovery_key_and_logs_it(machine, recovery_key):
    machine.run("bootctl set-oneshot recovery.efi")
    before = machine.boot_id()
    offset = len(machine.console())
    machine.ssh("systemctl reboot")
    machine.close()
    deadline = time.monotonic() + 300
    while "rd.systemd.unit=recovery.target" not in machine.console()[offset:]:
        assert time.monotonic() < deadline, "the recovery image did not start"
        time.sleep(2)
    # The menu is on the screen, whose keyboard QEMU's monitor types on.
    time.sleep(15)
    for key in [*keys("2"), *keys(recovery_key.strip()), *keys("r")]:
        with open(machine.file("monitor.in"), "w") as monitor:
            monitor.write(f"sendkey {key}\n")
        time.sleep(0.2)
    machine.wait_for_ssh()
    assert machine.boot_id() != before
    machine.run(f"mkdir -p {LOG} && mount -o subvol=@recovery /dev/mapper/root {LOG}")
    try:
        log = machine.run(f"cat {LOG}/recovery.log")
    finally:
        machine.run(f"umount {LOG}")
    assert re.search(r"Z opened the disk with the recovery key$", log, re.M)
    # The release still opens with the TPM.
    assert "TPM2 token unlocks volume" in machine.run("journalctl -b -o cat -u systemd-cryptsetup@root.service")
