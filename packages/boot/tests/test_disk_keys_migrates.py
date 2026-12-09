"""disk-keys on the installed machine: a TPM2 slot bound as before policy
references, which any boot phase could unseal, is moved at the next start
to one for the initrd alone, and the TPM still unlocks the disk. The slot is
enrolled with the recovery key, which only the host knows; it reaches the
machine through standard input, into /run, which is memory."""

import json

import pytest

pytestmark = pytest.mark.system_installed

ROOT = "/dev/disk/by-partlabel/shapebit"


def tpm2(machine):
    header = json.loads(machine.run(f"cryptsetup luksDump --dump-json-metadata {ROOT}"))
    return [token for token in header["tokens"].values() if token["type"] == "systemd-tpm2"]


def test_a_slot_without_the_initrd_reference_moves_at_the_next_start(machine, recovery_key):
    machine.run("umask 077; cat > /run/recovery", input=recovery_key)
    try:
        machine.run("systemd-cryptenroll --unlock-key-file=/run/recovery --tpm2-device=auto --tpm2-pcrs=7 "
                    "--tpm2-public-key=/run/systemd/tpm2-pcr-public-key.pem --tpm2-public-key-pcrs=11 "
                    f"--wipe-slot=tpm2 {ROOT}")
    finally:
        machine.run("rm -f /run/recovery")
    [before] = tpm2(machine)
    assert "tpm2_pubkey_ref" not in before
    machine.reboot()
    [after] = tpm2(machine)
    assert after["tpm2_pubkey_ref"] == "initrd" and after["tpm2_pubkey"] == before["tpm2_pubkey"]
    log = machine.run("journalctl -b -o cat -u systemd-cryptsetup@root.service")
    assert "TPM2 token unlocks volume" in log
