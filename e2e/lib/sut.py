"""The system under test, as commands see it: pairs what the screen shows with
the state underneath. Access is the development SSH key that QEMU passes as a
systemd credential, as for every machine (testkit's machines.py); nothing is baked
into the medium."""

import json
import os
import pathlib
import shlex
import subprocess
import time

# The machines, whose sources dev e2e puts on PYTHONPATH: this file runs from a copy.
from testkit import machines

OWNER = os.environ["OWNER_NAME"]
# The machine restarts during the modules, so each command has its own connection.
MACHINE = machines.Machine(port=os.environ["SSH_PORT"], multiplex=False)


def ssh(command):
    return MACHINE.ssh(command)


def copy_dir(local, remote):
    """Copy a directory to the machine, through tar over SSH."""
    with subprocess.Popen(["tar", "-C", local, "-c", "."], stdout=subprocess.PIPE) as tar:
        done = subprocess.run(
            ["ssh", *MACHINE.ssh_options(), "root@127.0.0.1",
             f"mkdir -p {shlex.quote(remote)} && tar -C {shlex.quote(remote)} -x"],
            stdin=tar.stdout, capture_output=True, text=True,
        )  # fmt: skip
    if tar.returncode != 0 or done.returncode != 0:
        raise AssertionError(f"copying {local} to {remote}: {done.stderr}")


def run(command, check=True):
    done = ssh(command)
    if check and done.returncode != 0:
        raise AssertionError(f"{command}: {done.returncode}\n{done.stdout}\n{done.stderr}")
    return done.stdout


def wait_for_ssh(timeout=300):
    MACHINE.wait_for_ssh(timeout)


def wait_for_page(name, timeout=30):
    """The installer writes which page has just taken the keyboard. Its problem
    page ends the wait: nothing that follows will come."""
    command = "journalctl -b -o cat | grep -o 'Installer page: .*' | tail -n 1"
    deadline = time.monotonic() + timeout
    page = None
    while time.monotonic() < deadline:
        page = run(command).strip().removeprefix("Installer page: ")
        if page == name:
            return
        if page == "problem":
            break
        time.sleep(1)
    raise AssertionError(f"waiting for the installer's page {name}, on: {page}")


def remove_medium(query_isotovideo):
    """What the installer asks of a person, "remove the USB drive", as far as a
    fixed virtio disk can: the firmware no longer boots it. Takes the engine's
    query function, which only the test modules can reach."""
    for device, index in (("hd0-device", -1), ("hd1-device", 0)):
        query_isotovideo("backend_execute_qmp_command", {"query": {
            "execute": "qom-set",
            "arguments": {"path": f"/machine/peripheral/{device}", "property": "bootindex", "value": index},
        }})  # fmt: skip


def install_without_ui(password):
    """Install as `make disk` does, through installerctl: the update flow's
    installer is the download site's, whose pages its own run tested."""
    MACHINE.run("umask 077 && cat >/run/owner-password", input=password)
    run(f"shapebit-installerctl install --disk serial-target --user {OWNER} --password-file /run/owner-password "
        "--recovery-key-file /run/recovery-key")


def as_owner(command, check=True):
    """Run a command in the owner's session."""
    uid = run(f"id -u {OWNER}").strip()
    inner = f"XDG_RUNTIME_DIR=/run/user/{uid} {command}"
    return run(f"setpriv --reuid={OWNER} --regid={OWNER} --init-groups sh -c {shlex.quote(inner)}", check)


def hyprctl_json(what):
    return json.loads(as_owner(f"hyprctl --instance 0 -j {what}"))


def journal_on_failure(module):
    """A post_fail_hook for the test module named module: what the machine
    logged since it booted, the owner's session included, and its core dumps,
    the last in full, go next to the results as journal-MODULE.txt. A
    screenshot shows that something failed; this shows why. The engine reports
    the module's failure even if this fails too."""

    def post_fail_hook(self):
        parts = []
        for command in (
            "journalctl -b -o short-precise --no-pager",
            "coredumpctl list --no-pager",
            "coredumpctl info --no-pager",
        ):
            done = ssh(command)
            parts.append(f"$ {command}\n{done.stdout}{done.stderr}")
        pathlib.Path(f"journal-{module}.txt").write_text("\n".join(parts), encoding="utf-8")

    return post_fail_hook


def wait_for(predicate, timeout=60):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if predicate():
            return
        time.sleep(1)
    raise AssertionError(f"not true after {timeout}s: {predicate}")
