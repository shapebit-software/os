"""Installs this tree's features into a running ShapeBit, to see a change on
the real system without building the image (README.md): every feature's
install rules, as the image's packages install them, but only what goes under
/usr; /etc and /var are machine state. MACHINE (machines.py) is the
machine: the VM that `make vm` runs, reached over SSH; this computer, when it
runs ShapeBit, reached through the host's engine, which is root there
(container.py); or the simulator that `make simulate` runs (simulator/README.md).
There, apply.py makes the features that changed system extensions over
/usr, and refreshes the units of those features and of the features that
require them (their specs); the next boot drops the extensions, and so does
--reset, at once.

Usage: dev sync [--reset]   (make sync, or make unsync, in the development
                            image, with the settings the Makefile exports)"""

import io
import os
import pathlib
import re
import shlex
import shutil
import subprocess
import sys
import tarfile

from testkit import machines as machine

ROOT = pathlib.Path(__file__).resolve().parents[3]

# The simulator's container (simulator/simulate.py); SIMULATOR names another,
# such as the hidden one that takes the shots.
SIMULATOR = "shapebit-simulator"


def simulator():
    return os.environ.get("SIMULATOR") or SIMULATOR


def plumbed():
    """The environment, with plumbing's rules for the Makefiles from this tree
    (packages/plumbing/README.md)."""
    return {**os.environ, "PLUMBING": str(ROOT / "packages/plumbing/make")}


def stage(directory):
    """Each feature's /usr, from its install rules, in DIRECTORY/<feature>."""
    shutil.rmtree(directory, ignore_errors=True)
    for makefile in sorted((ROOT / "packages").glob("*/Makefile")):
        feature = makefile.parent.name
        subprocess.run(["make", "-s", "-C", makefile.parent, "install", f"DESTDIR={directory / feature}",
                        f"IMAGE_VERSION={machine.setting('IMAGE_VERSION')}",
                        f"IMAGE_REVISION={machine.setting('IMAGE_REVISION')}",
                        f"FEDORA={machine.setting('FEDORA_VERSION')}"], check=True, env=plumbed())


def requires(feature):
    """The features that FEATURE's spec requires."""
    spec = next((ROOT / "packages" / feature).glob("*.spec"), None)
    return re.findall(r"^Requires:\s*shapebit-(\S+)", spec.read_text(), re.M) if spec else []


def archive(directory):
    """A tar of DIRECTORY's features, each its usr folder only, owned by root,
    and a list of the features it requires, `requires`."""
    def as_root(info):
        info.uid = info.gid = 0
        info.uname = info.gname = "root"
        return info

    data = io.BytesIO()
    with tarfile.open(fileobj=data, mode="w") as tar:
        for feature in sorted(directory.iterdir()):
            if (feature / "usr").is_dir():
                tar.add(feature / "usr", f"{feature.name}/usr", filter=as_root)
                listing = "".join(f"{name}\n" for name in requires(feature.name)).encode()
                info = as_root(tarfile.TarInfo(f"{feature.name}/requires"))
                info.size = len(listing)
                tar.addfile(info, io.BytesIO(listing))
    return data.getvalue()


def command(remote):
    """How to run REMOTE, a command, as root on MACHINE: its argv."""
    target = machine.setting("MACHINE")
    if target == "vm":
        vm = machine.Machine(multiplex=False)
        return ["ssh", *vm.ssh_options(), f"root@{vm.address}", shlex.join(remote)]
    if target == "local":
        # The host's engine is root on the host: a container in its process
        # namespace enters the host's namespaces, so the command runs there.
        return [*shlex.split(os.environ["ENGINE"]), "run", "--rm", "-i", "--privileged", "--pid=host",
                "--security-opt", "label=disable", os.environ["DEV_IMAGE"],
                "nsenter", "--target", "1", "--all", *remote]
    if target == "simulator":
        return [*shlex.split(os.environ["ENGINE"]), "exec", "-i", simulator(), *remote]
    sys.exit(f"error: MACHINE={target}: expected vm, local, or simulator")


def main(argv):
    if argv not in ([], ["--reset"]):
        sys.exit(__doc__)
    reset = argv == ["--reset"]
    directory = machine.path("BUILD") / "sync"
    stage(directory)
    script = (pathlib.Path(__file__).parent / "apply.py").read_text()
    settings = ["SYNC_RESET=1"] if reset else []
    # Every feature goes, for the units of those that require a changed one;
    # only PACKAGE's are laid over /usr, or taken away.
    if os.environ.get("PACKAGE"):
        settings.append(f"SYNC_PACKAGES={os.environ['PACKAGE']}")
    if subprocess.run(command(["env", *settings, "python3", "-c", script]), input=archive(directory)).returncode:
        sys.exit("error: the machine did not take the tree; is it running? Start one with: sbd vm, or sbd simulate")
