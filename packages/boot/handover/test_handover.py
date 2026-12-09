"""packages/boot/handover/handover, on fake cryptsetup, udevadm, disk-keys, and
systemctl, and a folder of EFI variables: it moves the slot only when the TPM
unlocked the disk, starts the next queued handover once, and always restarts.
It runs with only the commands its dracut module puts in the initrd."""

import re
import shutil
import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

SCRIPT = package_dir(__file__) / "handover" / "handover"
MODULE = package_dir(__file__) / "handover" / "module-setup.sh"
FAKES = ("cryptsetup", "udevadm", "systemctl")
GUID = "4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"


def efi(text):
    """An EFI variable's file: attributes, then UTF-16 text."""
    return b"\x06\x00\x00\x00" + text.encode("utf-16-le")


@pytest.fixture
def run(tmp_path):
    bin_dir, variables, log = tmp_path / "bin", tmp_path / "efivars", tmp_path / "log"
    bin_dir.mkdir()
    variables.mkdir()
    # The initrd's commands: those the module installs, real but for FAKES;
    # systemd's own; disk-keys where its module installs it.
    installed = re.search(r"inst_multiple (.*)", MODULE.read_text())[1].split()
    for name in installed:
        if name not in FAKES:
            (bin_dir / name).symlink_to(shutil.which(name))
    for name in (*FAKES, "disk-keys"):
        fake = bin_dir / name if name != "disk-keys" else tmp_path / name
        fake.write_text(f'#!/bin/sh\necho "{name} $*" >>{log}\n'
                        f'[ "{name} $1" != "cryptsetup open" ] || [ ! -e {tmp_path}/refuses ]\n')
        fake.chmod(0o755)

    def run(selected, entries, refuses=False):
        if refuses:
            (tmp_path / "refuses").touch()
        (variables / f"LoaderEntrySelected-{GUID}").write_bytes(efi(selected + "\0"))
        (variables / f"LoaderEntries-{GUID}").write_bytes(efi("".join(entry + "\0" for entry in entries)))
        done = subprocess.run([SCRIPT], capture_output=True, text=True, env={
            "PATH": str(bin_dir), "VARS": str(variables), "DISK": "/dev/disk", "DISK_KEYS": str(tmp_path / "disk-keys")})
        assert done.returncode == 0, done.stderr
        oneshot = variables / f"LoaderEntryOneShot-{GUID}"
        next_entry = oneshot.read_bytes()[4:].decode("utf-16-le").rstrip("\0") if oneshot.exists() else None
        return log.read_text().splitlines(), next_entry

    return run


ENTRIES = ["bootc_shapebit-1.conf", "handover-01.efi", "handover-02.efi"]


def test_it_moves_the_slot_then_starts_the_next_handover(run):
    ran, next_entry = run("handover-01.efi", ENTRIES)
    assert ran == ["udevadm wait --timeout=60 /dev/disk", "cryptsetup open --token-only /dev/disk root",
                   "disk-keys --handover", "cryptsetup close root", "systemctl --no-block reboot"]
    assert next_entry == "handover-02.efi"


def test_the_last_handover_leaves_the_default_entry_to_start(run):
    ran, next_entry = run("handover-02.efi", ENTRIES)
    assert next_entry is None and ran[-1] == "systemctl --no-block reboot"


def test_a_refusing_tpm_moves_nothing_and_restarts(run):
    ran, _ = run("handover-01.efi", ENTRIES, refuses=True)
    assert "disk-keys --handover" not in ran and ran[-1] == "systemctl --no-block reboot"
