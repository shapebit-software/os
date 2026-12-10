"""extension-host, built and run as the session runs it, with extensions
outside their sandbox (EXTENSION_SANDBOX=none, which only tests set) and its
waits a hundred times shorter (EXTENSION_HOST_FAST), against a socket in the
shell's place: it tells the shell of every extension there is, gives it what
one shows and it what the person did, merges a flood, drops a line too long,
starts none that asks for more than it was given, stops one that says no
hello, and turns off one that keeps failing."""

import json
import os
import queue
import shutil
import socket
import subprocess
import threading
import time

import pytest
from testkit import package_dir

HERE = package_dir(__file__)

pytestmark = pytest.mark.integration

FLOOD = """#!/usr/bin/python3
import sys
print('{"hello": {"api": 1}}', flush=True)
for n in range(2000):
    print('{"item": {"id": "flood", "label": "%d"}}' % n)
print('{"item": {"id": "long", "label": "' + "x" * 70000 + '"}}')
print('{"item": {"id": "flood", "label": "last"}}', flush=True)
sys.stdin.read()
"""
CRASH = """#!/usr/bin/python3
print('{"hello": {"api": 1}}', flush=True)
raise SystemExit(3)
"""
SILENT = """#!/usr/bin/python3
import sys
sys.stdin.read()
"""


def extension(root, id, program, permissions=None):
    folder = root / id
    folder.mkdir(parents=True)
    (folder / "manifest.json").write_text(json.dumps(
        {"id": id, "name": id, "version": "1", "api": 1, "exec": "main.py", "permissions": permissions or {}}))
    (folder / "main.py").write_text(program)
    (folder / "main.py").chmod(0o755)


@pytest.fixture(scope="module")
def host_binary(tmp_path_factory):
    if not shutil.which("cargo"):
        pytest.skip("cargo is missing: run in the development image, as `make test-integration` does")
    copy = tmp_path_factory.mktemp("build") / "user-extensions"
    shutil.copytree(HERE, copy, ignore=shutil.ignore_patterns("target", "Cargo.lock", "__pycache__"))
    subprocess.run(["cargo", "generate-lockfile", "--offline", "--quiet"], cwd=copy, check=True)
    subprocess.run(["cargo", "build", "--offline", "--quiet"], cwd=copy, check=True)
    return copy / "target" / "debug" / "extension-host"


class Shell:
    """The shell's end of the socket: what the host says, line by line."""

    def __init__(self, path):
        self.server = socket.socket(socket.AF_UNIX)
        self.server.bind(str(path))
        self.server.listen(1)
        self.lines = queue.Queue()
        self.connection = None
        threading.Thread(target=self.accept, daemon=True).start()

    def accept(self):
        self.connection, _ = self.server.accept()
        for line in self.connection.makefile():
            self.lines.put(json.loads(line))

    def send(self, message):
        self.connection.sendall((json.dumps(message) + "\n").encode())

    def until(self, test, seconds=15):
        """The first line that passes the test, and those before it."""
        seen = []
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            try:
                line = self.lines.get(timeout=0.2)
            except queue.Empty:
                continue
            seen.append(line)
            if test(line):
                return line, seen
        raise AssertionError(f"not said in {seconds} s; said: {seen[-5:]}")


@pytest.fixture
def session(tmp_path, host_binary):
    extensions = tmp_path / "data" / "shapebit" / "extensions"
    counter = extensions / "example.counter"
    shutil.copytree(HERE / "example", counter)
    extension(extensions, "test.flood", FLOOD)
    extension(extensions, "test.crash", CRASH)
    extension(extensions, "test.silent", SILENT)
    extension(extensions, "test.unasked", SILENT, {"network": True})
    config = tmp_path / "config" / "shapebit"
    config.mkdir(parents=True)
    on = ["example.counter", "test.flood", "test.crash", "test.silent", "test.unasked"]
    (config / "extensions.json").write_text(json.dumps({"on": on}))
    shell = Shell(tmp_path / "shell.sock")
    # The SDK as it is installed: the module extension of the package shapebit.
    python = tmp_path / "python" / "shapebit"
    python.mkdir(parents=True)
    (python / "extension.py").symlink_to(HERE / "sdk" / "extension.py")
    env = dict(os.environ, XDG_DATA_HOME=str(tmp_path / "data"), XDG_CONFIG_HOME=str(tmp_path / "config"),
               EXTENSIONS_SOCKET=str(tmp_path / "shell.sock"), EXTENSION_SANDBOX="none", EXTENSION_HOST_FAST="1",
               PYTHONPATH=str(tmp_path / "python"))
    env.pop("INVOCATION_ID", None)
    host = subprocess.Popen([host_binary], env=env, stderr=subprocess.PIPE, text=True)
    yield shell, config / "extensions.json", host
    host.kill()
    host.wait()


def test_the_shell_hears_of_every_extension_and_what_one_shows(session):
    shell, _, _ = session
    line, _ = shell.until(lambda l: "catalog" in l)
    states = {entry["id"]: entry["state"] for entry in line["catalog"]}
    assert states["example.counter"] == "on"
    assert states["test.unasked"] == "asks"
    line, _ = shell.until(lambda l: l.get("state", {}).get("id") == "example.counter" and l["state"]["items"])
    assert line["state"]["items"]["count"]["label"] == "0"
    assert line["state"]["panels"]["counter"]["rows"][1]["id"] == "add"


def test_what_the_person_does_reaches_the_extension(session):
    shell, _, _ = session
    shell.until(lambda l: l.get("state", {}).get("id") == "example.counter" and l["state"]["items"])
    shell.send({"id": "example.counter", "event": {"row": "add"}})
    line, _ = shell.until(lambda l: l.get("state", {}).get("id") == "example.counter"
                          and l["state"]["items"]["count"]["label"] == "1")
    assert line["state"]["panels"]["counter"]["rows"][0]["value"] == "1"


def test_a_flood_is_merged_and_a_line_too_long_is_dropped(session):
    shell, _, _ = session
    _, seen = shell.until(lambda l: l.get("state", {}).get("id") == "test.flood"
                          and l["state"]["items"].get("flood", {}).get("label") == "last")
    floods = [l for l in seen if l.get("state", {}).get("id") == "test.flood"]
    assert len(floods) < 50, "a state for every line, not merged"
    assert "long" not in floods[-1]["state"]["items"]


def test_one_that_keeps_failing_is_turned_off_and_one_silent_is_stopped(session):
    shell, settings, host = session
    end = time.monotonic() + 20
    while time.monotonic() < end and "test.crash" in json.loads(settings.read_text())["on"]:
        time.sleep(0.2)
    assert "test.crash" not in json.loads(settings.read_text())["on"]
    host.kill()
    log = host.stderr.read()
    assert "test.crash: failed 5 times in 10 minutes: turned off" in log
    assert "test.silent: said no hello in 10 seconds: stopped" in log
    assert "test.flood: a line longer than 64 KiB" in log
    assert "test.unasked: started" not in log
