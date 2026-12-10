"""disk-keys on the installed machine: when the TPM refuses, as after a
firmware update changed PCR 7, the person types the recovery key once, and
disk-keys lets the TPM open the disk again, which it leaves a note of for
the session. The refusal: the TPM slot is bound to a PCR 7 value that the
computer never has. The recovery key lives only on the host: it reaches the
machine through standard input, and the screen's keyboard (QEMU's monitor)."""

import json

import pytest

pytestmark = pytest.mark.system_installed

ROOT = "/dev/disk/by-partlabel/shapebit"


def tpm2(machine):
    header = json.loads(machine.run(f"cryptsetup luksDump --dump-json-metadata {ROOT}"))
    return [token for token in header["tokens"].values() if token["type"] == "systemd-tpm2"]


def test_after_the_recovery_key_the_tpm_opens_the_disk_again(machine, recovery_key):
    machine.run("umask 077; cat > /run/recovery", input=recovery_key)
    try:
        machine.run("systemd-cryptenroll --unlock-key-file=/run/recovery --tpm2-device=auto "
                    f"--tpm2-pcrs=7:sha256={'0' * 64} --tpm2-public-key=/run/systemd/tpm2-pcr-public-key.pem "
                    f"--tpm2-public-key-pcrs=11 --tpm2-public-key-policyref=initrd --wipe-slot=tpm2 {ROOT}")
    finally:
        machine.run("rm -f /run/recovery")
    [refused] = tpm2(machine)
    machine.reboot_typing(recovery_key.strip())
    assert machine.ssh("test -e /run/shapebit/disk-keys/resealed").returncode == 0
    [token] = tpm2(machine)
    assert token["keyslots"] != refused["keyslots"] and token["tpm2_pubkey_ref"] == "initrd"
    # The next start needs no key.
    machine.reboot()
    assert "TPM2 token unlocks volume" in machine.run("journalctl -b -o cat -u systemd-cryptsetup@root.service")
    assert machine.ssh("test -e /run/shapebit/disk-keys/resealed").returncode != 0
