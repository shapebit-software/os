"""`make simulate` (README.md): the tree's desktop in a window on this
computer's display, on fake system services, apart from this computer: a
container of the development image, which has the OS's own packages, with no
network, a home folder of its own in BUILD, and the host's display only
through its Wayland socket. The tree goes in as `make sync` puts it into a
machine (tools/dev/sync/sync.py), so `make watch MACHINE=simulator` keeps it up
to date; then session.sh runs the session, as the developer, until its window
closes.

Hidden, with --headless, the same session runs in a container of its own,
shapebit-simulator-headless, with a home of its own, on Mutter with no screen
instead of the host's display, until --stop: for the shots (shots.py), which
it can be driven through (`qs ipc`), and which `make sync MACHINE=simulator
SIMULATOR=shapebit-simulator-headless` updates.

Usage: dev simulate [--headless | --stop]   (make simulate, in the development
                      image, with the host's display; SCENARIO is a name in scenarios/)"""

import os
import pathlib
import shlex
import subprocess
import sys
import time

from testkit import machines as machine
import sync

HERE = pathlib.Path(__file__).resolve().parent

RUNTIME = f"/run/user/{os.getuid()}"
HIDDEN = "shapebit-simulator-headless"
# The hidden display's size, which the shots are.
SIZE = "1600x900"
# The shell, as its unit runs it; from outside its session, so on any display.
SHELL = ["qs", "--path", "/usr/share/shapebit/shell"]
IPC = [*SHELL, "ipc", "--any-display"]


def engine(*args, **options):
    return subprocess.run([*shlex.split(os.environ["ENGINE"]), *args], **options)


def scenario():
    """The scenario's file, by its name in SCENARIO."""
    name = os.environ.get("SCENARIO") or "laptop"
    path = HERE / "scenarios" / f"{name}.toml"
    if not path.exists():
        names = ", ".join(sorted(p.stem for p in path.parent.glob("*.toml")))
        sys.exit(f"error: SCENARIO={name}: expected one of {names}")
    return path


def start(home, hidden=False):
    """The container, as root, which installs the tree; the developer's files,
    and their accounts, at the same paths as on the host; the host's display,
    unless hidden."""
    uid, gid = os.getuid(), os.getgid()
    args = ["run", "-d", "--rm", "--init", "--name", sync.simulator(), "--network", "none",
            "--security-opt", "label=disable", "-v", f"{sync.ROOT}:{sync.ROOT}", "-v", f"{home}:{home}",
            "-v", "/etc/passwd:/etc/passwd:ro", "-v", "/etc/group:/etc/group:ro",
            "--tmpfs", f"{RUNTIME}:mode=0700,uid={uid},gid={gid}"]
    if not hidden:
        display = pathlib.Path(os.environ["XDG_RUNTIME_DIR"]) / os.environ["WAYLAND_DISPLAY"]
        args += ["-v", f"{display}:/run/host-wayland"]
    # The GPU, with the groups that may use it.
    if pathlib.Path("/dev/dri").exists():
        args += ["--device", "/dev/dri"]
        for group in sorted({p.stat().st_gid for p in pathlib.Path("/dev/dri").iterdir()}):
            args += ["--group-add", str(group)]
    engine("rm", "-f", sync.simulator(), capture_output=True)
    engine(*args, os.environ["DEV_IMAGE"], "sleep", "infinity", check=True, stdout=subprocess.DEVNULL)
    # Its session's settings, which also tell apply.py that this is the simulator.
    settings = f"SIMULATOR_USER={uid}\nSIMULATOR_GROUP={gid}\nHOME={home}\nXDG_RUNTIME_DIR={RUNTIME}\n"
    engine("exec", "-i", sync.simulator(), "sh", "-c", "cat >/run/simulator", input=settings.encode(), check=True)


def prepare(home, hidden=False):
    """The container, with the tree in it, and what a sign-in makes."""
    home.mkdir(parents=True, exist_ok=True)
    start(home, hidden)
    os.environ["MACHINE"] = "simulator"
    sync.main([])
    # What a sign-in makes, as systemd does there (user-runtime-dir@):
    # the person's wallpaper folder (packages/wallpaper/choices).
    engine("exec", sync.simulator(), "sh", "-c", 'install -d /var/lib/shapebit/wallpaper && /usr/libexec/shapebit/wallpaper-folder "$1"',
           "sh", str(os.getuid()), check=True)


def as_person(home, *command, detach=False, **options):
    """A command in the simulator, as the developer, in their session's environment."""
    terminal = ["-t"] if sys.stdin.isatty() and not detach else []
    return engine("exec", "-d" if detach else "-i", *terminal, "--user", f"{os.getuid()}:{os.getgid()}",
                  "-w", str(sync.ROOT), "-e", f"HOME={home}", "-e", f"XDG_RUNTIME_DIR={RUNTIME}",
                  sync.simulator(), *command, **options)


def hidden_home():
    return machine.path("BUILD") / "simulator" / "headless" / "home"


def start_hidden():
    """The hidden simulator, until the shell answers."""
    os.environ["SIMULATOR"] = HIDDEN
    home = hidden_home()
    prepare(home, hidden=True)
    as_person(home, "env", f"SIMULATOR_HEADLESS={SIZE}", str(HERE / "session.sh"), str(scenario()), detach=True, check=True)
    end = time.monotonic() + 90
    while time.monotonic() < end:
        if as_person(home, *IPC, "show", capture_output=True).returncode == 0:
            return home
        time.sleep(1)
    if not os.environ.get("KEEP"):
        stop_hidden()
    sys.exit(f"error: the hidden simulator's shell did not start; KEEP=1 keeps {HIDDEN} to look into")


def stop_hidden():
    engine("rm", "-f", HIDDEN, capture_output=True)


def main(argv):
    if argv == ["--headless"]:
        start_hidden()
        print(f"{HIDDEN}: running; dev simulate --stop ends it")
        return
    if argv == ["--stop"]:
        stop_hidden()
        return
    if argv:
        sys.exit(__doc__)
    path = scenario()
    home = machine.path("BUILD") / "simulator" / "home"
    try:
        prepare(home)
        as_person(home, "env", "WAYLAND_DISPLAY=/run/host-wayland", str(HERE / "session.sh"), str(path))
    finally:
        engine("rm", "-f", sync.simulator(), capture_output=True)
