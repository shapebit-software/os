"""packages/boot/computer-key/computer-key: it asks for a key at the next
start, shows the key the initrd made (disk-keys), and wipes the earlier
ones only once the new one still opens the disk; and on the installed
machine, the key made at a restart opens the disk, the one before stops once
kept, and the TPM still unlocks it."""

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
# The TPM in slot 0, the installer's recovery key in 1, the new one in 2.
HEADER = {"tokens": {"0": {"type": "systemd-tpm2", "keyslots": ["0"]},
                     "1": {"type": "systemd-recovery", "keyslots": ["1"]},
                     "2": {"type": "systemd-recovery", "keyslots": ["2"]}}}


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
        return ""

    monkeypatch.setattr(computer_key, "run", run)
    return ran


@pytest.fixture
def made(tmp_path):
    made = tmp_path / "recovery-key"
    made.write_text(json.dumps({"key": KEY, "keyslot": 2}))
    return made


def test_the_recovery_keys_are_found_in_the_header():
    assert computer_key.recovery_tokens(HEADER) == {"1": 1, "2": 2}


def test_asking_leaves_the_request_for_the_initrd(tmp_path):
    request = tmp_path / "disk-keys" / "new-recovery-key"
    assert computer_key.ask(request) == {"asked": True}
    assert request.exists()
    assert computer_key.show(tmp_path / "none", request) == {"asked": True}
    # Settings sees that a key is asked for without asking for a password.
    assert request.stat().st_mode & 0o777 == 0o644
    assert computer_key.cancel(request) == {"asked": False}
    assert not request.exists()


def test_the_key_made_is_shown(made, tmp_path):
    assert computer_key.show(made, tmp_path / "none") == {"key": KEY}


def test_nothing_asked_nothing_shown(tmp_path):
    assert computer_key.show(tmp_path / "none", tmp_path / "none") == {"asked": False}


def test_keeping_checks_the_new_key_then_wipes_only_the_earlier_ones(commands, made):
    assert computer_key.keep("/dev/disk", made) == {}
    steps = [" ".join(command) for command, _ in commands]
    assert steps == ["cryptsetup open --test-passphrase --disable-external-tokens --key-file=- /dev/disk",
                     "cryptsetup luksDump --dump-json-metadata /dev/disk",
                     "cryptsetup -q luksKillSlot /dev/disk 1",
                     "cryptsetup token remove --token-id 1 /dev/disk"]
    # The key reaches cryptsetup only on its standard input.
    assert commands[0][1] == KEY
    assert not made.exists()


def test_a_new_key_that_does_not_open_the_disk_wipes_nothing(commands, made):
    commands.fail = "--test-passphrase"
    with pytest.raises(computer_key.Failure, match="old one still does"):
        computer_key.keep("/dev/disk", made)
    assert not any("luksKillSlot" in " ".join(command) for command, _ in commands)
    assert made.exists()


def test_keeping_without_a_new_key_is_an_error(commands, tmp_path):
    with pytest.raises(computer_key.Failure, match="No new key was made"):
        computer_key.keep("/dev/disk", tmp_path / "none")
    assert not commands


def test_an_unknown_step_is_refused(capsys):
    assert computer_key.main(["make"]) == 2


@pytest.mark.system_installed
def test_a_key_made_at_a_restart_opens_the_disk_and_the_one_before_stops_once_kept(machine, recovery_key):
    opens = "cryptsetup open --test-passphrase --disable-external-tokens --key-file=- " + computer_key.DISK

    def computer(step):
        done = machine.ssh(f"/usr/libexec/shapebit/computer-key {step}")
        assert done.returncode == 0, done.stdout + done.stderr
        return json.loads(done.stdout)

    assert computer("ask") == {"asked": True}
    machine.reboot()
    key = computer("show")["key"]
    try:
        # Until kept, both keys open the disk.
        assert machine.ssh(opens, input=key).returncode == 0
        assert machine.ssh(opens, input=recovery_key).returncode == 0
        assert computer("keep") == {}
        assert machine.ssh(opens, input=recovery_key).returncode != 0
        assert computer("show") == {"asked": False}
        # The TPM unlocked the disk at this start.
        log = machine.ssh("journalctl -b -o cat -u systemd-cryptsetup@root.service").stdout
        assert "TPM2 token unlocks volume" in log
    finally:
        # The other tests know only the installer's key: it goes back in the
        # slot of the key made here, with its recovery token, so the disk
        # has two slots again. Both go through files in /run, which is memory.
        machine.ssh("umask 077; cat > /run/keys", input=f"{key}\n{recovery_key}")
        machine.ssh("sed -n 1p /run/keys | tr -d '\\n' > /run/new; sed -n 2p /run/keys | tr -d '\\n' > /run/old; "
                    f"cryptsetup luksChangeKey --key-file=/run/new {computer_key.DISK} /run/old; "
                    "rm -f /run/keys /run/new /run/old")
