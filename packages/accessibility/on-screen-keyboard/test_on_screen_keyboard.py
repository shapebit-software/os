"""The on-screen keyboard's helper, between a made-up Fcitx5 (python-dbusmock)
on a session bus of its own and a made-up keyboard on its standard input and
output: keycaps follow the layout, what Fcitx5 composes reaches the
keyboard, and the keys and choices reach Fcitx5."""

import json
import queue
import subprocess
import threading
import time

import dbus
import dbusmock
import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

HERE = package_dir(__file__)
# The helper, built here (make helper).
PROGRAM = HERE / "target" / "release" / "on-screen-keyboard"
BACKEND = "org.fcitx.Fcitx5.VirtualKeyboardBackend"


class Helper:
    def __init__(self):
        self.process = subprocess.Popen([PROGRAM], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
        self.told = queue.Queue()
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        for line in self.process.stdout:
            self.told.put(json.loads(line))

    def send(self, line):
        self.process.stdin.write(line + "\n")
        self.process.stdin.flush()

    def expect(self, key, timeout=10):
        end = time.monotonic() + timeout
        while (left := end - time.monotonic()) > 0:
            try:
                message = self.told.get(timeout=left)
            except queue.Empty:
                break
            if key in message:
                return message
        raise AssertionError(f"the helper told no {key!r}")

    def stop(self):
        self.process.stdin.close()
        self.process.wait(timeout=10)


@pytest.fixture
def backend(session_bus):
    """Fcitx5's side: the backend that takes the keyboard's keys."""
    server = dbusmock.DBusTestCase.spawn_server(BACKEND, "/virtualkeyboard", BACKEND + "1",
                                                system_bus=False, stdout=subprocess.DEVNULL)
    mock = dbus.Interface(session_bus.get_object(BACKEND, "/virtualkeyboard"), dbusmock.MOCK_IFACE)
    mock.AddMethod("", "ProcessKeyEvent", "uuubu", "", "")
    mock.AddMethod("", "SelectCandidate", "i", "", "")
    yield mock
    server.terminate()
    server.wait()


@pytest.fixture(scope="session", autouse=True)
def built():
    subprocess.run(["make", "-s", "-C", HERE, "helper"], check=True)


@pytest.fixture
def helper(session_bus):
    started = Helper()
    yield started
    started.stop()


def wait_for(predicate, timeout=10):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if result := predicate():
            return result
        time.sleep(0.05)
    raise AssertionError("it did not happen")


def test_keycaps_follow_the_layout(helper):
    helper.send("layout us")
    rows = helper.expect("rows")["rows"]
    assert [k["text"] for k in rows[0]][:3] == ["q", "w", "e"]
    assert rows[0][0] == {"text": "q", "shifted": "Q", "code": 24, "sym": 0x71, "shiftedSym": 0x51}
    helper.send("layout fr(azerty)")
    assert helper.expect("rows")["rows"][0][0]["text"] == "a"
    helper.send("layout ru")
    rows = helper.expect("rows")["rows"]
    assert rows[0][0]["text"] == "й" and rows[0][0]["shifted"] == "Й"
    # Each letter of the Russian alphabet but ё, on the three rows.
    assert len(rows[0]) == 12 and len(rows[1]) == 11


def test_a_layout_that_does_not_exist_answers_nothing(helper):
    helper.send("layout nowhere")
    helper.send("layout us")
    assert helper.expect("rows")["rows"][0][0]["text"] == "q"


def test_what_fcitx_composes_reaches_the_keyboard(helper, session_bus):
    def owned():
        return session_bus.name_has_owner("org.fcitx.Fcitx5.VirtualKeyboard")

    wait_for(owned)
    panel = dbus.Interface(session_bus.get_object("org.fcitx.Fcitx5.VirtualKeyboard", "/org/fcitx/virtualkeyboard/impanel"),
                           "org.fcitx.Fcitx5.VirtualKeyboard1")
    panel.UpdatePreeditArea("ni")
    assert helper.expect("preedit") == {"preedit": "ni"}
    panel.UpdateCandidateArea(["你", "尼"], False, True, -1, 0)
    assert helper.expect("candidates") == {"candidates": ["你", "尼"], "hasPrev": False, "hasNext": True, "cursor": 0}


def test_keys_and_choices_reach_fcitx(helper, backend):
    helper.send("key 110 57 0")
    helper.send("select 1")
    calls = wait_for(lambda: len(backend.GetCalls()) >= 3 and backend.GetCalls())
    assert [(name, [int(a) for a in args]) for _, name, args in calls] == [
        ("ProcessKeyEvent", [110, 57, 0, 0, 0]), ("ProcessKeyEvent", [110, 57, 0, 1, 0]),
        ("SelectCandidate", [1])]
