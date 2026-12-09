"""packages/recovery/menu/recovery, on fake cryptsetup, systemd-cryptenroll,
btrfs, mount, udevadm and systemctl, a folder of EFI variables, and what a
person types: it runs with only the commands its dracut module puts in the
initrd."""

import re
import shutil
import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

SCRIPT = package_dir(__file__) / "menu" / "recovery"
MODULE = package_dir(__file__) / "menu" / "module-setup.sh"
GUID = "4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"
KEY = "rbgbdvjl-tvitrrct-lcriblnu-cvkhncfr-etgnhiji-fjdtuthh-ifcdghrl-tdhffrjl"
FAKES = ("cryptsetup", "systemd-cryptenroll", "btrfs", "mount", "umount", "udevadm", "systemctl", "bash")
# Each fake logs how it ran; cryptsetup opens only with KEY on its input;
# systemd-cryptenroll logs the key it was given; btrfs fails if told to.
# Only the shell's builtins: the PATH has the initrd's commands alone.
FAKE = """#!/bin/sh
name=${{0##*/}}
echo "$name $*" >>"$WORK/log"
case "$name $1" in
  "cryptsetup open") IFS= read -r given; [ "$given" = "{key}" ] ;;
  "btrfs check") [ ! -e "$WORK/errors" ] ;;
  "systemd-cryptenroll --unlock-key-file="*) IFS= read -r given <"${{1#--unlock-key-file=}}"; echo "key $given" >>"$WORK/log" ;;
  "mount -o") mkdir -p "$4" ;;
esac
"""


def efi(text):
    return b"\x06\x00\x00\x00" + text.encode("utf-16-le")


@pytest.fixture
def menu(tmp_path):
    bin_dir, variables = tmp_path / "bin", tmp_path / "efivars"
    bin_dir.mkdir()
    variables.mkdir()
    installed = re.search(r"inst_multiple (.*)", MODULE.read_text())[1].split()
    for name in installed:
        if name not in FAKES:
            (bin_dir / name).symlink_to(shutil.which(name))
    for name in FAKES:
        (bin_dir / name).write_text(FAKE.format(key=KEY))
        (bin_dir / name).chmod(0o755)
    (tmp_path / "pcr.pem").write_text("key")

    def run(typed, entries=("bootc_shapebit-b-1.conf", "bootc_shapebit-a-1.conf"), errors=False, secure_boot=True):
        if errors:
            (tmp_path / "errors").touch()
        (variables / "SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c").write_bytes(
            b"\x06\x00\x00\x00" + bytes([secure_boot]))
        (variables / f"LoaderEntries-{GUID}").write_bytes(efi("".join(entry + "\0" for entry in entries)))
        done = subprocess.run([SCRIPT], input="".join(line + "\n" for line in typed), capture_output=True, text=True,
                              env={"PATH": str(bin_dir), "WORK": str(tmp_path), "VARS": str(variables),
                                   "DISK": "/dev/disk", "PCR_KEY": str(tmp_path / "pcr.pem"),
                                   "LOG_MOUNT": str(tmp_path / "recovery")})
        assert done.returncode == 0, done.stderr
        log = (tmp_path / "log").read_text().splitlines() if (tmp_path / "log").exists() else []
        oneshot = variables / f"LoaderEntryOneShot-{GUID}"
        next_entry = oneshot.read_bytes()[4:].decode("utf-16-le").rstrip("\0") if oneshot.exists() else None
        recovery_log = tmp_path / "recovery/recovery.log"
        return done.stdout, log, next_entry, recovery_log.read_text() if recovery_log.exists() else ""

    return run


def test_the_previous_release_starts_once_without_a_key(menu):
    out, log, next_entry, _ = menu(["1"])
    assert next_entry == "bootc_shapebit-a-1.conf"
    assert log == ["systemctl --no-block reboot"]
    assert "this once" in out


def test_with_one_release_there_is_none_to_go_back_to(menu):
    out, log, next_entry, _ = menu(["1", "r"], entries=("bootc_shapebit-b-1.conf", "recovery.efi"))
    assert next_entry is None and "no previous release" in out


def test_the_disk_opens_only_with_the_recovery_key_and_is_checked_read_only(menu):
    out, log, _, recovery_log = menu(["3", "not the key", KEY, "r"])
    assert out.count("does not open the disk") == 1
    assert "btrfs check --readonly /dev/mapper/root" in log
    assert "no errors" in out
    assert "opened the disk with the recovery key" in recovery_log and "checked the disk: no errors" in recovery_log


def test_errors_on_the_disk_are_reported(menu):
    out, _, _, recovery_log = menu(["2", KEY, "3", "r"], errors=True)
    assert "has errors" in out and "checked the disk: errors" in recovery_log


def test_three_wrong_keys_go_back_to_the_menu_and_nothing_runs(menu):
    out, log, _, recovery_log = menu(["5", "a", "b", "c", "r"])
    assert out.count("does not open the disk") == 3
    assert not any(line.startswith("bash") for line in log) and recovery_log == ""


def test_the_tpm_slot_is_made_again_with_the_key_bound_as_the_installer_binds_it(menu, tmp_path):
    _, log, _, _ = menu(["4", KEY, "r"])
    [enroll] = [line for line in log if line.startswith("systemd-cryptenroll")]
    for option in ("--wipe-slot=tpm2", "--tpm2-pcrs=7", f"--tpm2-public-key={tmp_path / 'pcr.pem'}",
                   "--tpm2-public-key-pcrs=11", "--tpm2-public-key-policyref=initrd"):
        assert option in enroll.split()
    assert f"key {KEY}" in log


def test_without_secure_boot_the_tpm_is_never_set_up(menu):
    out, log, _, _ = menu(["4", KEY, "r"], secure_boot=False)
    assert "Secure Boot is off" in out
    assert not any(line.startswith("systemd-cryptenroll") for line in log)


def test_a_shell_opens_once_the_disk_is_open(menu):
    _, log, _, recovery_log = menu(["5", KEY, "r"])
    assert "bash -i" in log and "opened a shell" in recovery_log


def test_restart_and_power_off(menu):
    assert menu(["r"])[1] == ["systemctl --no-block reboot"]
    assert menu(["p"])[1][-1] == "systemctl --no-block poweroff"
