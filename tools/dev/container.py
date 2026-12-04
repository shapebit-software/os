"""Run a command in the development image (images/development/Containerfile), as
the developer, in this repository, with their home folder, the host's network,
KVM for the VMs, the settings make exports (DEV_ENV, their names), and the
host's container engine (ENGINE), whose client in the image reaches it through
its socket. The repository and the home folder have the same paths in the image
as on the host, so the paths a command gives the engine are the host's.

With --desktop, also with what a VM's window needs from the host's session: its
Wayland display and PipeWire, in its runtime folder, the GPU, which renders for
the VM, and the USB devices. With DEV_NETWORK=private, the command gets a
network of its own instead of the host's, for servers that listen on every
address, such as openQA's VNC.

This runs on the host, so it needs Python's standard library alone.

Usage: dev container [--desktop] COMMAND...   (called by make, with ENGINE, DEV_IMAGE, and DEV_ENV)"""

import os
import pathlib
import shlex
import stat
import sys

import lint


def groups_of(path):
    """The groups of the devices and sockets at PATH, or in it: the developer
    may reach them only through the session's ACLs or the group, which the
    container doesn't carry."""
    path = pathlib.Path(path)
    entries = [path, *path.iterdir()] if path.is_dir() else [path]
    found = set()
    for entry in entries:
        try:
            mode = entry.stat().st_mode
        except OSError:
            continue
        if stat.S_ISCHR(mode) or stat.S_ISBLK(mode) or stat.S_ISSOCK(mode):
            found.add(entry.stat().st_gid)
    return [arg for gid in sorted(found) for arg in ("--group-add", str(gid))]


def device(path):
    return ["--device", path, *groups_of(path)] if os.path.exists(path) else []


def passed(*names):
    """The variables NAME... that are set, with their values: an engine run
    through sudo doesn't see the developer's environment."""
    return [arg for name in names if name in os.environ for arg in ("-e", f"{name}={os.environ[name]}")]


def engine_socket(engine):
    """The host's engine, and how the client in the image reaches it. Docker's
    socket is its group's; rootful Podman's is root's, unless its service gives
    it a group (tools/README.md)."""
    if engine == "docker":
        socket = os.environ.get("DOCKER_HOST", "unix:///var/run/docker.sock").removeprefix("unix://")
        return socket, ["-v", f"{socket}:/var/run/docker.sock", "-e", "ENGINE=docker"]
    if "podman" in engine:
        socket = os.environ.get("CONTAINER_HOST", "unix:///run/podman/podman.sock").removeprefix("unix://")
        return socket, ["-v", f"{socket}:/run/engine.sock", "-e", "ENGINE=podman",
                        "-e", "CONTAINER_HOST=unix:///run/engine.sock"]
    sys.exit(f"error: ENGINE={engine}: expected docker or podman")


def arguments(command, desktop=False):
    """The engine's arguments that run COMMAND in the development image."""
    cwd, home = os.getcwd(), os.environ["HOME"]
    args = ["run", "--rm", "--init", "--security-opt", "label=disable",
            "-v", f"{home}:{home}", "-v", f"{cwd}:{cwd}", "-w", cwd]
    args += passed("HOME", "USER", "MAKEFLAGS", "TERM", *os.environ["DEV_ENV"].split())
    # A package's lint resolves the shell and the modules from the checkout.
    roots = {"SHELL_QML": "shell", "QML_IMPORTS": "imports", "EXTENSION_QML": "extensions"}
    for name, kind in roots.items():
        value = os.environ.get(name) or " ".join(map(str, lint.qml_roots(kind)))
        args += ["-e", f"{name}={value}"]
    if os.environ.get("DEV_NETWORK", "host") != "private":
        args += ["--network", "host"]
    if sys.stdin.isatty():
        args += ["-it"]
    # The developer's own user ID and groups, so that what the command writes
    # is theirs, with the host's accounts. ENGINE is root-capable (Makefile),
    # so it runs the container as root unless told otherwise.
    args += ["--user", f"{os.getuid()}:{os.getgid()}",
             "-v", "/etc/passwd:/etc/passwd:ro", "-v", "/etc/group:/etc/group:ro"]
    for gid in os.getgroups():
        args += ["--group-add", str(gid)]
    args += device("/dev/kvm")
    # The GPU, for the VMs' windows and the hidden simulator's display (dev shots).
    args += device("/dev/dri")
    socket, client = engine_socket(os.environ["ENGINE"])
    if not pathlib.Path(socket).is_socket():
        sys.exit(f"error: {socket}: no socket of ENGINE={os.environ['ENGINE']} (tools/README.md)")
    args += client + groups_of(socket)
    if desktop:
        if not {"XDG_RUNTIME_DIR", "WAYLAND_DISPLAY"} <= os.environ.keys():
            sys.exit("error: --desktop needs XDG_RUNTIME_DIR and WAYLAND_DISPLAY")
        runtime = os.environ["XDG_RUNTIME_DIR"]
        args += ["-v", f"{runtime}:{runtime}", *passed("XDG_RUNTIME_DIR", "WAYLAND_DISPLAY", "LANG")]
        # USB devices, as they come and go, for a VM to borrow (DEVICES): QEMU
        # opens only those that this computer lets the developer open.
        if os.path.isdir("/dev/bus/usb"):
            args += ["-v", "/dev/bus/usb:/dev/bus/usb", "--device-cgroup-rule", "c 189:* rwm"]
    return args + [os.environ["DEV_IMAGE"], *command]


def main(argv):
    desktop = argv[:1] == ["--desktop"]
    command = argv[1:] if desktop else argv
    if not command:
        sys.exit(__doc__)
    for name in ("ENGINE", "DEV_IMAGE", "DEV_ENV"):
        if name not in os.environ:
            sys.exit(f"error: {name} is not set (make sets it)")
    # ENGINE may be a command with arguments, such as "sudo podman".
    engine = shlex.split(os.environ["ENGINE"])
    os.execvp(engine[0], [*engine, *arguments(command, desktop)])
