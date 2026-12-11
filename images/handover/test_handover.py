"""The handover image on the installed machine: two of them, from the disk's
PCR key to a throwaway one and back, placed on the ESP as os-update places
them, start one after the other in one restart: the first adds a TPM2 slot
for the throwaway key, the second unlocks the disk with it, and the release
starts after, unlocked by the TPM, and wipes the slot of the other key."""

import base64
import hashlib
import json
import os
import pathlib
import shutil
import subprocess

import pytest
from testkit import machines

pytestmark = pytest.mark.system_installed(update=False, development_keys=True)

HERE = pathlib.Path(__file__).resolve().parent
ROOT = "/dev/disk/by-partlabel/shapebit"


def fingerprint(key):
    public = subprocess.run(["openssl", "pkey", "-in", key, "-pubout"], check=True, capture_output=True).stdout
    return subprocess.run(["sha256sum"], input=public, check=True, capture_output=True).stdout.split()[0].decode()


def build(keys, name, previous, current, output):
    """A handover image from the PCR key PREVIOUS to CURRENT, with KEYS'
    Secure Boot key, as `make handover` builds one."""
    directory = output.parent / name
    directory.mkdir()
    for suffix in ("secureboot.key", "secureboot.crt"):
        shutil.copy(keys / f"{machines.setting('SIGNING_KEY')}-{suffix}", directory / f"dev-{suffix}")
    shutil.copy(previous, directory / "dev-pcr-previous.key")
    shutil.copy(current, directory / "dev-pcr.key")
    subprocess.run([HERE / "build.sh", machines.setting("DESKTOP_IMAGE"), output], check=True, cwd=machines.ROOT,
                   env={**os.environ, "KEYS_DIR": str(directory), "SIGNING_KEY": "dev"})


@pytest.fixture(scope="module")
def handovers(tmp_path_factory):
    """Two handover images: from the release's PCR key to a throwaway one,
    and back."""
    work = tmp_path_factory.mktemp("handover")
    keys = machines.path("KEYS_DIR")
    release = keys / f"{machines.setting('SIGNING_KEY')}-pcr.key"
    throwaway = work / "throwaway.key"
    subprocess.run(["openssl", "genpkey", "-quiet", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048",
                    "-out", throwaway], check=True)
    build(keys, "there", release, throwaway, work / "there.efi")
    build(keys, "back", throwaway, release, work / "back.efi")
    return [work / "there.efi", work / "back.efi"], fingerprint(release)


def tpm2(machine):
    header = json.loads(machine.run(f"cryptsetup luksDump --dump-json-metadata {ROOT}"))
    return [token for token in header["tokens"].values() if token["type"] == "systemd-tpm2"]


def os_update(machine, code, *args):
    """CODE run on the machine with os-update's module as os_update, as root."""
    load = ("import importlib.machinery as m, importlib.util as u, shutil, sys\n"
            "loader = m.SourceFileLoader('os_update', '/usr/libexec/shapebit/os-update')\n"
            "os_update = u.module_from_spec(u.spec_from_loader('os_update', loader))\n"
            "loader.exec_module(os_update)\n"
            "os_update.RUN.mkdir(exist_ok=True)\n")
    return machine.run(f"python3 - {' '.join(args)}", input=load + code)


def slot_key(token):
    return hashlib.sha256(base64.b64decode(token["tpm2_pubkey"])).hexdigest()


def test_handovers_move_the_slot_and_the_release_starts_after(machine, handovers):
    images, release_key = handovers
    [before] = tpm2(machine)
    machine.run("mkdir -p /run/handover")
    for image in images:
        with open(image, "rb") as file:
            subprocess.run(["ssh", *machine.ssh_options(), f"root@{machine.address}",
                            f"cat > /run/handover/{image.name}"], stdin=file, check=True)
    # os-update's own placement, of the chain as the metadata's targets,
    # copied from /run instead of downloaded.
    os_update(machine, "from tuf.api.metadata import TargetFile\n"
                       "paths = [f'/run/handover/{name}' for name in sys.argv[1:]]\n"
                       "chain = [TargetFile.from_file(path, path) for path in paths]\n"
                       "os_update.Bootc(sys.stderr).hand_over(chain, lambda info, path: shutil.copy(info.path, path))\n",
              *(image.name for image in images))
    # bootc still reads the ESP, whose entries the handovers are not.
    machine.run("bootc status")
    machine.reboot()
    [after] = tpm2(machine)
    assert after == before and slot_key(after) == release_key
    assert "TPM2 token unlocks volume" in machine.run("journalctl -b -o cat -u systemd-cryptsetup@root.service")
    assert "earlier PCR keys" in machine.run("journalctl -b -o cat -u shapebit-disk-keys.service")
    os_update(machine, "os_update.Bootc(sys.stderr).drop_handovers()\n")
