"""What someone with the computer in hand can leave on the ESP, which nothing
protects, for systemd-stub to pass to the initrd: a credential encrypted to
this computer's TPM, which systemd accepts and which needs only the TPM's
public key, so here no PCRs, as from another system started on it. One names
a unit to run in the initrd; another would be copied for the system, as one
for root's SSH keys is. Neither may reach the initrd or the system."""

import pytest

pytestmark = pytest.mark.system_installed

ESP = "/run/esp-test/esp"
PROOF = "/run/esp-test-ran"
UNIT = f"""[Unit]
DefaultDependencies=no
[Service]
Type=oneshot
ExecStart=/usr/bin/touch {PROOF}
"""
CREDENTIALS = {"systemd.extra-unit.esp-test.service": UNIT, "esp-test.secret": "left on the ESP\n"}


@pytest.fixture
def esp(machine):
    machine.run(f"mkdir -p {ESP} && mount /dev/disk/by-partlabel/esp {ESP}")
    yield ESP
    machine.run(f"mkdir -p {ESP} && (mountpoint -q {ESP} || mount /dev/disk/by-partlabel/esp {ESP}) && "
                f"rm -f {ESP}/loader/credentials/*esp-test*; umount {ESP}")


def test_a_credential_left_on_the_esp_reaches_neither_the_initrd_nor_the_system(machine, esp):
    for name, text in CREDENTIALS.items():
        machine.run(f"mkdir -p {esp}/loader/credentials && systemd-creds encrypt --with-key=tpm2 --tpm2-pcrs= "
                    f"--name={name} - {esp}/loader/credentials/{name}.cred", input=text)
    machine.run(f"umount {esp}")
    machine.reboot()
    assert machine.ssh(f"test -e {PROOF}").returncode != 0, "the credential's unit ran"
    for found in (machine.run("ls -R /run/credentials"), machine.run("journalctl -b -o cat")):
        assert not [line for line in found.splitlines() if "esp-test" in line]
    # The disk still opens with the TPM: the credentials are only measured.
    assert "TPM2 token unlocks volume" in machine.run("journalctl -b -o cat -u systemd-cryptsetup@root.service")
