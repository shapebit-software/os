"""Prepare this computer for developing ShapeBit (tools/README.md), after
install.sh, which installs what the host needs, the sbd launcher, and runs
this: do each step that is missing, saying what it does and asking before
anything that needs root. Everything else runs in the development image. It
runs on the host, with Python's standard library alone.

1. The container engine: Docker, if this user may use it, else rootful Podman
   (`sudo podman`), kept in local.mk, which the Makefile includes and Git
   ignores. ENGINE in the environment wins.
2. The repository's submodules, such as the wallpapers' pictures
   (packages/wallpaper/backgrounds), as the checkout pins them.
3. The VM devices' rule (testkit/vm-devices.rules), so that a VM may borrow
   this computer's cameras and Bluetooth radios.
4. The development image (make development), which every goal runs in.

Usage: make setup [YES=1]   (YES=1 answers yes to every question)"""

import os
import pathlib
import shutil
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
LOCAL = ROOT / "local.mk"
RULE = ROOT / "testkit" / "vm-devices.rules"
INSTALLED_RULE = pathlib.Path("/etc/udev/rules.d/70-vm-devices.rules")


def usable(path):
    """Whether this user may read and write PATH, a device or a socket."""
    return os.path.exists(path) and os.access(path, os.R_OK | os.W_OK)


def engine(environ, which=shutil.which, socket=usable):
    """The engine to use, and why, or None and what is missing."""
    if environ.get("ENGINE"):
        return environ["ENGINE"], "ENGINE is set in the environment"
    if which("docker") and socket("/var/run/docker.sock"):
        return "docker", "Docker is installed and this user may use its socket"
    if which("podman"):
        return "sudo podman", "Podman is installed; it builds the medium as root"
    if which("docker"):
        return None, "join the group docker (sudo usermod -aG docker $USER), then sign in again"
    return None, "install Docker or Podman (README.md#requirements)"


HEADER = "# This computer's settings, which make setup writes; Git ignores this file."


def local_settings(text, chosen):
    """local.mk's text with ENGINE set to CHOSEN, keeping its other lines."""
    kept = [line for line in text.splitlines() if not line.startswith(("ENGINE", HEADER.split(",")[0]))]
    return "\n".join([HEADER, *kept, f"ENGINE ?= {chosen}"]) + "\n"


def ask(question, yes):
    if yes:
        print(f"{question} yes")
        return True
    try:
        return input(f"{question} [y/N] ").strip().lower() in ("y", "yes")
    except EOFError:
        print("no")
        return False


def run(*command):
    print("+", " ".join(command))
    return subprocess.run(command).returncode == 0


def setup(yes=False):
    ok, skipped = True, []
    chosen, why = engine(os.environ)
    if chosen is None:
        print(f"missing: a container engine: {why}")
        return False
    print(f"engine: {chosen} ({why})")
    current = LOCAL.read_text() if LOCAL.exists() else ""
    if f"ENGINE ?= {chosen}" not in current and not os.environ.get("ENGINE"):
        LOCAL.write_text(local_settings(current, chosen))
        print(f"wrote {LOCAL.relative_to(ROOT)}: ENGINE ?= {chosen}")

    ok &= run("git", "-C", str(ROOT), "submodule", "update", "--init")

    if INSTALLED_RULE.exists() and INSTALLED_RULE.read_bytes() == RULE.read_bytes():
        print(f"devices: {INSTALLED_RULE} is up to date")
    elif ask(f"Install {INSTALLED_RULE}, so that VMs may borrow cameras and Bluetooth radios (sudo)?", yes):
        ok &= run("sudo", "install", "-Dm644", str(RULE), str(INSTALLED_RULE))
        ok &= run("sudo", "udevadm", "control", "--reload")
        ok &= run("sudo", "udevadm", "trigger", "--subsystem-match=usb")
    else:
        skipped.append("the VM devices' rule")

    if ask("Build the development image now (make development; it takes a while the first time)?", yes):
        ok &= run("make", "-C", str(ROOT), "development", f"ENGINE={chosen}")
    else:
        skipped.append("the development image, which the first make goal builds")
    if skipped:
        print(f"skipped: {', '.join(skipped)}; sbd setup again does them")
    print("ready: try sbd check" if ok else "not ready: see above")
    return ok


def main(argv):
    if argv not in ([], ["--yes"]):
        sys.exit(__doc__)
    sys.exit(not setup(yes=argv == ["--yes"]))
