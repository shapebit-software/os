"""The person's own extensions run apart from the shell: the example, turned
on from a terminal, runs in its sandbox within its scope's limits, and the
shell hears it without an error. Only capture's programs see the screen: grim
does, and the same program under another name does not."""

import shlex
import sys

from testapi import *

sys.path.insert(0, get_var("CASEDIR") + "/lib")
import sut

post_fail_hook = sut.journal_on_failure("extensions")

EXAMPLE = "example.counter"


def home():
    return sut.run(f"getent passwd {sut.OWNER}").split(":")[5].strip()


def owner_env():
    """The session's display, which the owner's user manager knows."""
    environment = sut.as_owner("systemctl --user show-environment")
    return dict(line.split("=", 1) for line in environment.splitlines() if "=" in line)


def scope():
    """The example's scope, by its description, or ""."""
    units = sut.as_owner("systemctl --user list-units --type=scope --no-legend --plain")
    return next((line.split()[0] for line in units.splitlines() if f"Extension {EXAMPLE}" in line), "")


def top_rows_lit(path):
    """How many bytes of a PPM's top 40 rows are not black: the bar and the
    wallpaper there, unless the capture was refused."""
    script = ("import sys; d = open(sys.argv[1], 'rb').read(); h = d.split(b'\\n', 3); "
              "w = int(h[1].split()[0]); print(sum(1 for b in h[3][:w * 3 * 40] if b))")
    return int(sut.run(f"python3 -c {shlex.quote(script)} {path}"))


def run(self):
    folder = f"{home()}/.local/share/shapebit/extensions"
    sut.as_owner(f"mkdir -p {folder} && ln -sfn /usr/share/shapebit/extension-example {folder}/{EXAMPLE}"
                 f" && HOME={home()} shapebit-extensions enable {EXAMPLE} --yes")
    sut.wait_for(lambda: scope() != "", 60)
    limits = sut.as_owner(f"systemctl --user show -p MemoryMax -p TasksMax -p BindsTo {scope()}")
    assert "MemoryMax=268435456" in limits, limits
    assert "TasksMax=64" in limits, limits
    assert "BindsTo=shapebit-extension-host.service" in limits, limits
    # In its sandbox: its root has no home of the person's.
    pid = sut.as_owner(f"pgrep -u {sut.OWNER} -n -f /app/counter.py").strip()
    assert pid, "the example does not run"
    assert sut.run(f"ls /proc/{pid}/root/home 2>/dev/null | wc -l").strip() == "0"
    log = sut.as_owner("journalctl --user -u shapebit-extension-host -b --no-pager -o cat")
    lines = [line for line in log.splitlines() if line.startswith(f"{EXAMPLE}: ")]
    assert lines and lines[0].startswith(f"{EXAMPLE}: started"), log
    assert len(lines) == 1, "the example said what the host refused:\n" + "\n".join(lines)
    shell = sut.as_owner("journalctl --user -u shapebit-shell -b --no-pager -o cat")
    assert "Extensions: " not in shell, [line for line in shell.splitlines() if "Extensions: " in line]

    # The screen: grim, which capture runs, sees it; a copy of it does not.
    # Hyprland answers a refused capture with a frame of its own, black but
    # for a notice in the middle, so the copy succeeds and sees nothing.
    display = owner_env()["WAYLAND_DISPLAY"]
    sut.as_owner(f"WAYLAND_DISPLAY={display} grim -t ppm /tmp/allowed.ppm")
    sut.as_owner("cp /usr/bin/grim /tmp/notgrim")
    sut.as_owner(f"WAYLAND_DISPLAY={display} /tmp/notgrim -t ppm /tmp/denied.ppm")
    assert top_rows_lit("/tmp/allowed.ppm") > 0, "grim saw nothing"
    assert top_rows_lit("/tmp/denied.ppm") == 0, "a copy of grim saw the screen"
    sut.as_owner(f"HOME={home()} shapebit-extensions disable {EXAMPLE} && rm -f /tmp/allowed.ppm /tmp/denied.ppm /tmp/notgrim")
    sut.wait_for(lambda: scope() == "", 30)
