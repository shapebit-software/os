"""packages/boot/disk-keys/disk-keys, on fake cryptsetup, systemd-cryptenroll,
and mount, which keep a LUKS2 header as JSON: the TPM2 slot follows the PCR
key and policy reference of the UKI that booted, a new slot is checked before
the old one goes, the TPM opens the disk again after the recovery key had
to, with Secure Boot on, and a recovery key Settings asked for is made and
checked, while the earlier keys stay."""

import base64
import json
import os
import re
import shutil
import subprocess
import sys
import textwrap

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

SCRIPT = package_dir(__file__) / "disk-keys" / "disk-keys"
MODULE = package_dir(__file__) / "disk-keys" / "module-setup.sh"
FAKES = ("cryptsetup", "systemd-cryptenroll", "mount", "umount", "keyctl")
# What dracut's base module puts in every initrd, of what disk-keys runs.
BASE = ("mkdir", "rm")
KEY = "rbgbdvjl-tvitrrct-lcriblnu-cvkhncfr-etgnhiji-fjdtuthh-ifcdghrl-tdhffrjl"
OLD_PEM = b"-----BEGIN PUBLIC KEY-----\nold\n-----END PUBLIC KEY-----\n"
NEW_PEM = b"-----BEGIN PUBLIC KEY-----\nnew\n-----END PUBLIC KEY-----\n"

# One program for every faked command, which it tells by the name it runs as.
FAKE = textwrap.dedent("""\
    #!/usr/bin/env python3
    import base64, json, os, sys
    state_file = os.environ["FAKE_STATE"]
    state = json.load(open(state_file))
    name, args = os.path.basename(sys.argv[0]), sys.argv[1:]
    state["log"].append(" ".join([name] + args))
    header = state["header"]

    def add(token):
        slot = str(max([int(s) for s in header["keyslots"]] + [-1]) + 1)
        header["keyslots"][slot] = {}
        token["keyslots"] = [slot]
        header["tokens"][str(max([int(t) for t in header["tokens"]] + [-1]) + 1)] = token

    status = 0
    if name == "cryptsetup" and args[0] == "status":
        print("  type:    LUKS2\\n  device:  /dev/vda2")
    elif name == "cryptsetup" and args[0] == "luksDump":
        print(json.dumps(header))
    elif name == "cryptsetup" and args[0:2] == ["-q", "luksKillSlot"]:
        del header["keyslots"][args[3]]
    elif name == "cryptsetup" and args[0:2] == ["token", "remove"]:
        del header["tokens"][args[3]]
    elif name == "cryptsetup" and args[0] == "open":
        token = next((args[i + 1] for i, a in enumerate(args) if a == "--token-id"), None)
        typed = sys.stdin.read() if "--key-file=-" in args else None
        status = 1 if state.get("open_fails") or token in state.get("refused", []) or \
            (typed is not None and state.get("passphrase") not in (None, typed)) else 0
    elif name == "keyctl" and args[0] == "search":
        status = 0 if state.get("typed") else 1
        print("123" if status == 0 else "")
    elif name == "keyctl" and args[0] == "pipe":
        sys.stdout.write("\\0".join(state["typed"]))
    elif name == "systemd-cryptenroll" and "--recovery-key" in args:
        add({"type": "systemd-recovery"})
        print("A secret recovery key has been generated for this volume:\\n\\n    " + state["key"])
    elif name == "systemd-cryptenroll":
        option = lambda key: next(a.split("=", 1)[1] for a in args if a.startswith(key + "="))
        if any(a.startswith("--unlock-key-file=") for a in args):
            state["unlocked_with"] = open(option("--unlock-key-file")).read()
        pem = open(option("--tpm2-public-key"), "rb").read()
        add({"type": "systemd-tpm2", "tpm2_pubkey": base64.b64encode(pem).decode(),
             "tpm2_pubkey_ref": option("--tpm2-public-key-policyref")})
    json.dump(state, open(state_file, "w"))
    sys.exit(status)
""")


@pytest.fixture
def machine(tmp_path):
    """Runs disk-keys on a disk whose header and state the test sets."""
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    fake = bin_dir / "fake"
    fake.write_text(FAKE.replace("/usr/bin/env python3", sys.executable))
    fake.chmod(0o755)
    for name in FAKES:
        (bin_dir / name).symlink_to(fake)
    # Only the initrd's commands, which the module installs (a regression:
    # one it lacked enrolled a new slot at every start).
    for name in (*re.search(r"inst_multiple (.*)", MODULE.read_text())[1].split(), *BASE):
        if name not in FAKES:
            (bin_dir / name).symlink_to(shutil.which(name))
    (tmp_path / "new.pem").write_bytes(NEW_PEM)
    out = tmp_path / "run"
    variables = tmp_path / "efivars"
    variables.mkdir()

    class Machine:
        state = {"log": [], "key": KEY, "header": {"keyslots": {}, "tokens": {}}}

        def tpm2(self, pem, ref="initrd"):
            slot = str(len(self.state["header"]["keyslots"]))
            self.state["header"]["keyslots"][slot] = {}
            self.state["header"]["tokens"][str(len(self.state["header"]["tokens"]))] = {
                "type": "systemd-tpm2", "keyslots": [slot], "tpm2_pubkey": base64.b64encode(pem).decode(),
                **({"tpm2_pubkey_ref": ref} if ref else {})}

        def recovery(self):
            slot = str(len(self.state["header"]["keyslots"]))
            self.state["header"]["keyslots"][slot] = {}
            self.state["header"]["tokens"][str(len(self.state["header"]["tokens"]))] = {
                "type": "systemd-recovery", "keyslots": [slot]}

        def request(self):
            request = out / "machine" / "lib" / "shapebit" / "disk-keys" / "new-recovery-key"
            request.parent.mkdir(parents=True)
            request.touch()
            return request

        def run(self, *args):
            state_file = tmp_path / "state.json"
            state_file.write_text(json.dumps(self.state))
            done = subprocess.run([SCRIPT, *args], capture_output=True, text=True, env={
                **os.environ, "PATH": str(bin_dir), "FAKE_STATE": str(state_file),
                "PCR_KEY": str(tmp_path / "new.pem"), "OUT": str(out), "VARS": str(variables)})
            assert done.returncode == 0, done.stderr
            self.state = json.loads(state_file.read_text())
            return done

        def tokens(self, kind):
            return [t for t in self.state["header"]["tokens"].values() if t["type"] == kind]

        def ran(self, command):
            return [line for line in self.state["log"] if line.startswith(command)]

        def secure_boot(self, on=True, setup=False):
            for name, value in (("SecureBoot", on), ("SetupMode", setup)):
                (variables / f"{name}-8be4df61-93ca-11d2-aa0d-00e098032b8c").write_bytes(b"\x06\0\0\0" + bytes([value]))

        recovery_key = out / "recovery-key"
        resealed = out / "resealed"

    return Machine()


def test_a_slot_on_the_booted_key_and_reference_is_left_alone(machine):
    machine.tpm2(NEW_PEM)
    machine.run()
    assert not machine.ran("systemd-cryptenroll") and not machine.ran("cryptsetup -q luksKillSlot")


def test_a_slot_on_an_earlier_key_moves_to_the_booted_one(machine):
    machine.tpm2(OLD_PEM)
    machine.recovery()
    machine.run()
    [tpm2] = machine.tokens("systemd-tpm2")
    assert base64.b64decode(tpm2["tpm2_pubkey"]) == NEW_PEM and tpm2["tpm2_pubkey_ref"] == "initrd"
    # The old slot goes only after the new one unlocked the disk.
    log = machine.state["log"]
    assert log.index(next(line for line in log if line.startswith("cryptsetup open --test-passphrase --token-only"))) \
        < log.index("cryptsetup -q luksKillSlot /dev/vda2 0")
    assert len(machine.tokens("systemd-recovery")) == 1


def test_a_slot_without_the_initrd_reference_moves_too(machine):
    machine.tpm2(NEW_PEM, ref=None)
    machine.run()
    [tpm2] = machine.tokens("systemd-tpm2")
    assert tpm2["tpm2_pubkey_ref"] == "initrd"


def test_a_new_slot_that_does_not_unlock_is_wiped_and_the_old_one_kept(machine):
    machine.tpm2(OLD_PEM)
    machine.state["open_fails"] = True
    done = machine.run()
    [tpm2] = machine.tokens("systemd-tpm2")
    assert base64.b64decode(tpm2["tpm2_pubkey"]) == OLD_PEM
    assert "keeping the old one" in done.stderr


def test_without_a_request_no_recovery_key_is_made(machine):
    machine.tpm2(NEW_PEM)
    machine.run()
    assert not machine.recovery_key.exists()


def test_a_requested_recovery_key_is_made_kept_in_run_and_the_old_one_stays(machine):
    machine.tpm2(NEW_PEM)
    machine.recovery()
    request = machine.request()
    machine.run()
    made = json.loads(machine.recovery_key.read_text())
    assert made["key"] == KEY
    assert len(machine.tokens("systemd-recovery")) == 2
    assert made["keyslot"] == int(machine.tokens("systemd-recovery")[1]["keyslots"][0])
    assert machine.recovery_key.stat().st_mode & 0o077 == 0
    assert not request.exists()
    # It was checked, as a passphrase, without the TPM2 token plugin.
    assert machine.ran("cryptsetup open --test-passphrase --disable-external-tokens")


def test_a_recovery_key_that_does_not_open_the_disk_is_not_shown_and_asked_for_again(machine):
    machine.tpm2(NEW_PEM)
    request = machine.request()
    machine.state["open_fails"] = True
    machine.run()
    assert not machine.recovery_key.exists()
    assert request.exists()
    # The key no one saw is wiped.
    assert not machine.tokens("systemd-recovery")


def test_a_machine_whose_root_is_not_encrypted_is_left_alone(machine, tmp_path):
    machine.state["header"] = {"keyslots": {}, "tokens": {}}
    fake = tmp_path / "bin" / "cryptsetup"
    fake.unlink()
    fake.write_text("#!/bin/sh\nexit 4\n")
    fake.chmod(0o755)
    machine.run()
    assert not machine.ran("systemd-cryptenroll")


def test_the_handover_adds_a_slot_unchecked_and_leaves_a_requested_key_for_the_release(machine):
    machine.tpm2(OLD_PEM)
    request = machine.request()
    # The handover can't unlock with the new slot, which needs the new key's
    # signature: it keeps the old one.
    machine.state["open_fails"] = True
    machine.run("--handover")
    assert [base64.b64decode(t["tpm2_pubkey"]) for t in machine.tokens("systemd-tpm2")] == [OLD_PEM, NEW_PEM]
    assert request.exists() and not machine.recovery_key.exists()
    # A second handover to the same key adds nothing and wipes nothing.
    machine.run("--handover")
    assert len(machine.tokens("systemd-tpm2")) == 2 and not machine.ran("cryptsetup -q luksKillSlot")


def test_the_release_wipes_the_slots_of_earlier_keys_once_its_own_unlocks(machine):
    machine.tpm2(OLD_PEM)
    machine.tpm2(NEW_PEM)
    machine.state["open_fails"] = True
    machine.run()
    assert len(machine.tokens("systemd-tpm2")) == 2, "kept while its own slot does not unlock"
    machine.state["open_fails"] = False
    done = machine.run()
    [tpm2] = machine.tokens("systemd-tpm2")
    assert base64.b64decode(tpm2["tpm2_pubkey"]) == NEW_PEM
    assert "earlier PCR keys" in done.stderr


def refused(machine, typed=(KEY,)):
    """A disk whose TPM refused at this start, opened with what was typed."""
    machine.tpm2(NEW_PEM)
    machine.recovery()
    machine.state.update(refused=["0"], passphrase=KEY, typed=list(typed))


def test_after_the_recovery_key_the_tpm_opens_the_disk_again(machine):
    refused(machine)
    machine.secure_boot()
    machine.run()
    [tpm2] = machine.tokens("systemd-tpm2")
    assert base64.b64decode(tpm2["tpm2_pubkey"]) == NEW_PEM and tpm2["tpm2_pubkey_ref"] == "initrd"
    assert tpm2["keyslots"] != ["0"], "the refused slot goes"
    assert machine.state["unlocked_with"] == KEY
    assert machine.resealed.exists()
    assert len(machine.tokens("systemd-recovery")) == 1


def test_the_key_that_opens_the_disk_is_used_of_those_typed(machine):
    refused(machine, typed=("wrong", KEY))
    machine.secure_boot()
    machine.run()
    assert machine.state["unlocked_with"] == KEY


@pytest.mark.parametrize("on, setup", [(False, False), (False, True)])
def test_without_secure_boot_the_tpm_stays_refused(machine, on, setup):
    refused(machine)
    machine.secure_boot(on, setup)
    done = machine.run()
    assert not machine.ran("systemd-cryptenroll") and not machine.resealed.exists()
    assert "Secure Boot is off" in done.stderr


def test_without_a_typed_key_nothing_changes(machine):
    refused(machine, typed=())
    machine.secure_boot()
    machine.run()
    assert not machine.ran("systemd-cryptenroll") and not machine.resealed.exists()


def test_a_new_slot_that_does_not_unlock_either_is_wiped(machine):
    refused(machine)
    machine.state["refused"] = ["0", "2"]
    machine.secure_boot()
    machine.run()
    assert [t["keyslots"] for t in machine.tokens("systemd-tpm2")] == [["0"]]
    assert not machine.resealed.exists()
