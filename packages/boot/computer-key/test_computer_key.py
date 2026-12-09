"""packages/boot/computer-key/computer-key: it enrolls and checks the new
key before it wipes the earlier ones, and wipes nothing when the new key
fails; and on the installed machine, each new key opens the disk and the
one before no longer does, while the TPM still unlocks it."""

import importlib.machinery
import importlib.util
import json

import pytest
from testkit import package_dir

loader = importlib.machinery.SourceFileLoader("computer_key", str(package_dir(__file__) / "computer-key" / "computer-key"))
spec = importlib.util.spec_from_loader("computer_key", loader)
computer_key = importlib.util.module_from_spec(spec)
loader.exec_module(computer_key)

KEY = "rbgbdvjl-tvitrrct-lcriblnu-cvkhncfr-etgnhiji-fjdtuthh-ifcdghrl-tdhffrjl"
# A disk as the installer leaves it: the TPM in slot 1, a recovery key in 2.
HEADER = {"tokens": {"0": {"type": "systemd-tpm2", "keyslots": ["1"]},
                     "1": {"type": "systemd-recovery", "keyslots": ["2"]}}}


class Commands(list):
    """The commands run, in order, with their standard input; `fail` names
    one to fail."""
    fail = None


@pytest.fixture
def commands(monkeypatch):
    ran = Commands()

    def run(command, stdin=None):
        ran.append((command, stdin))
        if ran.fail and ran.fail in " ".join(command):
            raise computer_key.Failure("refused")
        if command[:2] == ["cryptsetup", "luksDump"]:
            return json.dumps(HEADER)
        if "--recovery-key" in command:
            return KEY + "\n"
        return ""

    monkeypatch.setattr(computer_key, "run", run)
    return ran


def test_the_recovery_slots_are_found_in_the_header():
    assert computer_key.recovery_slots(HEADER) == [2]


def test_the_key_is_found_in_what_cryptenroll_prints():
    assert computer_key.key_in(f"A secret recovery key has been generated:\n\n    {KEY}\n") == KEY
    assert computer_key.key_in("-".join(["abcdefgh"] * 8)) is None


def test_the_new_key_is_checked_before_the_old_one_is_wiped(commands):
    assert computer_key.renew("/dev/disk") == KEY
    steps = [" ".join(command) for command, _ in commands]
    assert steps == ["cryptsetup luksDump --dump-json-metadata /dev/disk",
                     "systemd-cryptenroll --unlock-tpm2-device=auto --recovery-key /dev/disk",
                     "cryptsetup open --test-passphrase --disable-external-tokens --key-file=- /dev/disk",
                     "systemd-cryptenroll --unlock-tpm2-device=auto --wipe-slot=2 /dev/disk"]
    # The key reaches cryptsetup only on its standard input.
    assert commands[2][1] == KEY


def test_a_new_key_that_does_not_open_the_disk_wipes_nothing(commands):
    commands.fail = "--test-passphrase"
    with pytest.raises(computer_key.Failure, match="old one still does"):
        computer_key.renew("/dev/disk")
    assert not any("--wipe-slot" in " ".join(command) for command, _ in commands)


def test_a_refusing_tpm_is_an_error(commands, capsys):
    commands.fail = "--recovery-key"
    assert computer_key.main() == 1
    assert json.loads(capsys.readouterr().out) == {"error": "refused"}


@pytest.mark.system_installed
def test_a_new_key_opens_the_disk_and_the_one_before_no_longer_does(machine, recovery_key):
    opens = "cryptsetup open --test-passphrase --disable-external-tokens --key-file=- " + computer_key.DISK

    def make():
        made = machine.ssh("/usr/libexec/computer-key")
        assert made.returncode == 0, made.stdout + made.stderr
        return json.loads(made.stdout)["key"]

    first = last = make()
    try:
        second = last = make()
        assert machine.ssh(opens, input=second).returncode == 0
        assert machine.ssh(opens, input=first).returncode != 0
        # The TPM still unlocks the disk at boot.
        tpm = machine.ssh("cryptsetup open --test-passphrase --token-only --token-type systemd-tpm2 " + computer_key.DISK)
        assert tpm.returncode == 0, tpm.stderr
    finally:
        # The other tests know only the installer's key: it opens the disk
        # again, as a passphrase, which the key made last unlocks. Both go
        # through files in /run, which is memory.
        machine.ssh("umask 077; cat > /run/keys", input=f"{last}\n{recovery_key}")
        machine.ssh("sed -n 1p /run/keys | tr -d '\\n' > /run/new; sed -n 2p /run/keys | tr -d '\\n' > /run/old; "
                    f"cryptsetup luksAddKey --key-file=/run/new {computer_key.DISK} /run/old; rm -f /run/keys /run/new /run/old")
