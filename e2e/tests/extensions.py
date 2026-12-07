"""The person's own extensions run apart from the shell: the example, turned
on from a terminal, runs in its sandbox within its scope's limits, and the
shell hears it without an error. Only capture's programs see the screen: grim
does, and the same program under another name does not."""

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


def run(self):
    folder = f"{home()}/.local/share/desktop/extensions"
    sut.as_owner(f"mkdir -p {folder} && ln -sfn /usr/share/desktop/extension-example {folder}/{EXAMPLE}"
                 f" && HOME={home()} desktop-extensions enable {EXAMPLE} --yes")
    sut.wait_for(lambda: scope() != "", 60)
    limits = sut.as_owner(f"systemctl --user show -p MemoryMax -p TasksMax -p BindsTo {scope()}")
    assert "MemoryMax=268435456" in limits, limits
    assert "TasksMax=64" in limits, limits
    assert "BindsTo=extension-host.service" in limits, limits
    # In its sandbox: its root has no home of the person's.
    pid = sut.as_owner(f"pgrep -u {sut.OWNER} -n -f /app/counter.py").strip()
    assert pid, "the example does not run"
    assert sut.run(f"ls /proc/{pid}/root/home 2>/dev/null | wc -l").strip() == "0"
    log = sut.as_owner("journalctl --user -u extension-host -b --no-pager -o cat")
    lines = [line for line in log.splitlines() if line.startswith(f"{EXAMPLE}: ")]
    assert lines and lines[0].startswith(f"{EXAMPLE}: started"), log
    assert len(lines) == 1, "the example said what the host refused:\n" + "\n".join(lines)
    shell = sut.as_owner("journalctl --user -u shell -b --no-pager -o cat")
    assert "Extensions: " not in shell, [line for line in shell.splitlines() if "Extensions: " in line]

    # The screen: grim, which capture runs, sees it; a copy of it does not.
    display = owner_env()["WAYLAND_DISPLAY"]
    allowed = sut.as_owner(f"WAYLAND_DISPLAY={display} grim /tmp/allowed.png && echo seen || echo refused", False)
    assert "seen" in allowed, allowed
    sut.as_owner("cp /usr/bin/grim /tmp/notgrim")
    denied = sut.as_owner(f"WAYLAND_DISPLAY={display} /tmp/notgrim /tmp/denied.png && echo seen || echo refused", False)
    assert "refused" in denied, denied
    sut.as_owner(f"HOME={home()} desktop-extensions disable {EXAMPLE} && rm -f /tmp/allowed.png /tmp/notgrim")
    sut.wait_for(lambda: scope() == "", 30)
