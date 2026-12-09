"""Installs a tree's features into this running ShapeBit, as root, for `make
sync` (sync.py, tools/README.md): reads from stdin a tar of one folder per
feature, each holding that feature's /usr and the features it requires
(`requires`); makes each feature whose files differ a system extension in
/run/extensions, which systemd-sysext lays over /usr until the next boot, or
until `make unsync` (SYNC_RESET=1) takes them away; and refreshes the running
units of those features and of the features that require them: each reloads,
if it says how (ExecReload=), or restarts; a unit that a feature only
extends, with a drop-in, only reloads.
In the simulator (tools/dev/simulator), which has neither systemd nor system
extensions, it copies the files in and runs the user units' reload commands
itself.
SYNC_PACKAGES, if set, names the only features it lays over /usr or takes away.
It runs on the machine with the standard library alone.

Usage: [SYNC_RESET=1] [SYNC_PACKAGES=...] python3 apply.py <features.tar
       (run by sync.py on the machine, through SSH or the host's engine)"""

import filecmp
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

# The simulator's session writes its settings here (simulator/session.sh).
SIMULATOR = pathlib.Path("/run/simulator")
EXTENSIONS = pathlib.Path("/run/extensions")
# The features changed but not yet refreshed, by an earlier run that failed
# on the way; until the next boot.
PENDING = pathlib.Path("/run/sync-pending")


def run(*command, check=True):
    return subprocess.run(command, check=check, capture_output=True, text=True).stdout


def os_release(path="/usr/lib/os-release"):
    fields = {}
    for line in pathlib.Path(path).read_text().splitlines():
        name, _, value = line.partition("=")
        if value:
            fields[name] = value.strip().strip('"')
    return fields


def differs(tree, root=pathlib.Path("/")):
    """Whether a feature's files, in TREE, differ from those under ROOT:
    content and links. The image's os-release, which names the extensions'
    OS, stays the image's."""
    for path in sorted((tree / "usr").rglob("*")):
        relative = path.relative_to(tree)
        installed = root / relative
        if path.is_dir() and not path.is_symlink() or relative.as_posix() == "usr/lib/os-release":
            continue
        if path.is_symlink():
            if not installed.is_symlink() or os.readlink(path) != os.readlink(installed):
                return True
        elif installed.is_symlink() or not installed.is_file() or not filecmp.cmp(path, installed, shallow=False):
            return True
    return False


def units(tree, directory, kind):
    """The services of a feature, in TREE, in systemd's DIRECTORY (system or
    user), as patterns that match a template's instances too: its own (KIND
    service), or those that its drop-ins extend (KIND service.d), such as the
    compositor's."""
    folder = tree / "usr" / "lib" / "systemd" / directory
    names = sorted(p.name.removesuffix(".d") for p in folder.glob(f"*.{kind}")) if folder.is_dir() else []
    return [name.replace("@.", "@*.") for name in names]


def to_refresh(tree, changed):
    """The features changed, and those that require one of them, such as the
    shell, which imports Themes."""
    refresh = list(changed)
    for folder in sorted(p for p in tree.iterdir() if p.is_dir()):
        requires = (folder / "requires").read_text().split() if (folder / "requires").exists() else []
        if folder.name not in refresh and set(requires) & set(changed):
            refresh.append(folder.name)
    return refresh


def reload_commands(tree):
    """The ExecReload= commands of a feature's user units and their drop-ins."""
    folder = tree / "usr" / "lib" / "systemd" / "user"
    files = sorted([*folder.glob("*.service"), *folder.glob("*.service.d/*.conf")]) if folder.is_dir() else []
    return [re.sub(r"^ExecReload=[-@:+!]*", "", line) for path in files
            for line in path.read_text().splitlines() if line.startswith("ExecReload=")]


def extend(tree, feature, os_id):
    """Makes FEATURE's files the system extension of its name: for this OS
    (OS_ID), with the labels that the policy gives the files' paths in /usr,
    as the image's have."""
    extension = EXTENSIONS / feature
    shutil.rmtree(extension, ignore_errors=True)
    shutil.copytree(tree / feature / "usr", extension / "usr", symlinks=True)
    (extension / "usr" / "lib" / "os-release").unlink(missing_ok=True)
    release = extension / "usr" / "lib" / "extension-release.d" / f"extension-release.{feature}"
    release.parent.mkdir(parents=True, exist_ok=True)
    release.write_text(f"ID={os_id}\n")
    if subprocess.run(["selinuxenabled"]).returncode == 0:
        policy = os_release("/etc/selinux/config")["SELINUXTYPE"]
        run("setfiles", "-F", "-r", extension, f"/etc/selinux/{policy}/contexts/files/file_contexts",
            extension / "usr")


def refresh_units(tree, directory, systemctl):
    """Refreshes a feature's running services through SYSTEMCTL (its command
    and options): its own reload, or else restart; those it only extends only
    reload, if they can, as restarting one, such as the login screen or
    systemd-homed, would end people's sessions."""
    own = units(tree, directory, "service")
    if own:
        run(*systemctl, "try-reload-or-restart", *own)
    extended = units(tree, directory, "service.d")
    if not extended:
        return
    active = run(*systemctl, "list-units", "--state=active", "--plain", "--no-legend", *extended)
    for unit in (line.split()[0] for line in active.splitlines() if line.strip()):
        if run(*systemctl, "show", "-p", "CanReload", "--value", unit).strip() == "yes":
            run(*systemctl, "reload", unit)


def simulator_reload(tree, refresh):
    """The user units' reload commands, as the simulator's person."""
    settings = os_release(SIMULATOR)
    for feature in refresh:
        for line in reload_commands(tree / feature):
            subprocess.run(["setpriv", f"--reuid={settings['SIMULATOR_USER']}",
                            f"--regid={settings['SIMULATOR_GROUP']}", "--clear-groups",
                            "env", f"HOME={settings['HOME']}", f"XDG_RUNTIME_DIR={settings['XDG_RUNTIME_DIR']}",
                            "bash", "-c", line], stdout=subprocess.DEVNULL)


def people(users, managers):
    """The people whose sessions to refresh, by name: of loginctl's USERS,
    those whose service manager runs, among the units MANAGERS
    (user@UID.service), but the greeter's, a system user's. One who just
    signed out is listed a while without it."""
    found = []
    for line in users.splitlines():
        uid, user = line.split()[:2]
        if int(uid) >= 1000 and f"user@{uid}.service" in managers:
            found.append(user)
    return found


def apply(tree):
    simulated = SIMULATOR.exists()
    release = os_release()
    if not simulated and release.get("ID") != "shapebit":
        sys.exit(f"error: this is {release.get('PRETTY_NAME')}, not ShapeBit; nothing was changed")
    # bootc usroverlay's writable /usr, of an older make sync, would hide the extensions.
    if not simulated and run("findmnt", "-n", "-o", "SOURCE", "/usr", check=False).strip() == "transient":
        sys.exit("error: /usr has a writable layer (bootc usroverlay); restart the machine first")
    reset = os.environ.get("SYNC_RESET") == "1"
    only = os.environ.get("SYNC_PACKAGES", "").split()

    # Changed are those whose files differ, or, for make unsync, those with an extension.
    changed = PENDING.read_text().split() if PENDING.exists() else []
    for folder in sorted(p for p in tree.iterdir() if p.is_dir()):
        feature = folder.name
        if only and feature not in only:
            continue
        if not ((EXTENSIONS / feature).is_dir() if reset else differs(folder)):
            continue
        if feature not in changed:
            changed.append(feature)
        PENDING.write_text("".join(f"{name}\n" for name in changed))
        if simulated:
            run("cp", "-dR", "--preserve=mode,timestamps", folder / "usr", "/")
        elif reset:
            shutil.rmtree(EXTENSIONS / feature)
        else:
            extend(tree, feature, release["ID"])
    if not changed:
        print("Nothing changed")
        return
    print(f"Changed: {' '.join(changed)}", flush=True)
    refresh = to_refresh(tree, changed)

    if simulated:
        simulator_reload(tree, refresh)
        PENDING.unlink()
        return
    run("systemd-sysext", "refresh")
    run("systemctl", "daemon-reload")
    for feature in refresh:
        refresh_units(tree / feature, "system", ["systemctl"])
    managers = run("systemctl", "list-units", "--state=active", "--no-legend", "--plain", "user@*.service").split()
    for user in people(run("loginctl", "list-users", "--no-legend"), managers):
        session = ["systemctl", "--user", "-M", f"{user}@"]
        run(*session, "daemon-reload")
        for feature in refresh:
            refresh_units(tree / feature, "user", session)
    PENDING.unlink()


def main():
    with tempfile.TemporaryDirectory() as folder:
        with tarfile.open(fileobj=sys.stdin.buffer, mode="r|") as tar:
            tar.extractall(folder, filter="fully_trusted")
        try:
            apply(pathlib.Path(folder))
        except subprocess.CalledProcessError as error:
            sys.exit(f"error: {' '.join(map(str, error.cmd))}: {error.stderr.strip() or error.returncode}")


if __name__ == "__main__":
    main()
