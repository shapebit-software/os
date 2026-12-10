"""desktop-extensions: lists the shell's extensions and the person's own,
turns them on and off in extensions.json as the shell and extension-host
keep it, keeps those the shell needs on, gives one of the person's own what
it asks for only once they agree, and links one from a folder."""

import importlib.machinery
import importlib.util
import json

import pytest
from testkit import package_dir

PATH = package_dir(__file__) / "command" / "desktop-extensions"


@pytest.fixture
def command(tmp_path, monkeypatch):
    shell = tmp_path / "shell"
    (shell / "extensions").mkdir(parents=True)
    for name in ("clock", "lock", "tray"):
        (shell / "extensions" / f"{name}.qml").write_text("Extension {}")
    (shell / "defaults.json").write_text(json.dumps({"essential": ["lock"]}))
    monkeypatch.setenv("DESKTOP_SHELL", str(shell))
    monkeypatch.setenv("XDG_CONFIG_HOME", str(tmp_path / "config"))
    monkeypatch.setenv("XDG_DATA_HOME", str(tmp_path / "data"))
    weather = tmp_path / "data" / "shapebit" / "extensions" / "org.example.weather"
    weather.mkdir(parents=True)
    (weather / "manifest.json").write_text(json.dumps({"id": "org.example.weather", "name": "Weather", "version": "1",
                                                       "api": 1, "exec": "w.py", "permissions": {"network": True}}))
    loader = importlib.machinery.SourceFileLoader("desktop_extensions", str(PATH))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("desktop_extensions", loader))
    loader.exec_module(module)
    return module


def settings(tmp_path):
    path = tmp_path / "config" / "shapebit" / "extensions.json"
    return json.loads(path.read_text()) if path.exists() else None


def test_it_lists_every_extension_and_whether_it_is_on(command):
    assert command.listing() == ["clock\ton", "lock\ton, needed", "tray\ton",
                                 "org.example.weather\toff\tasks for network"]


def test_turning_one_off_and_on_again_keeps_only_what_differs(command, tmp_path):
    assert command.main(["disable", "tray"]) == 0
    assert settings(tmp_path) == {"off": ["tray"]}
    assert command.listing()[2] == "tray\toff"
    assert command.main(["enable", "tray"]) == 0
    assert settings(tmp_path) is None


def test_what_the_shell_needs_stays_on(command, tmp_path):
    assert command.main(["disable", "lock"]) == 1
    assert settings(tmp_path) is None


def test_an_extension_that_is_not_there_is_refused(command):
    assert command.main(["enable", "weather"]) == 1


def test_other_settings_in_the_file_stay(command, tmp_path):
    path = tmp_path / "config" / "shapebit"
    path.mkdir(parents=True)
    (path / "extensions.json").write_text(json.dumps({"on": ["org.example.weather"]}))
    command.main(["disable", "clock"])
    assert settings(tmp_path) == {"on": ["org.example.weather"], "off": ["clock"]}


def test_ones_own_is_given_what_it_asks_for_only_once_agreed(command, tmp_path, monkeypatch):
    monkeypatch.setattr("builtins.input", lambda question: "n")
    assert command.main(["enable", "org.example.weather"]) == 1
    assert settings(tmp_path) is None
    assert command.main(["enable", "org.example.weather", "--yes"]) == 0
    assert settings(tmp_path) == {"granted": {"org.example.weather": ["network"]}, "on": ["org.example.weather"]}
    assert command.listing()[-1] == "org.example.weather\ton\tasks for network"
    assert command.main(["disable", "org.example.weather"]) == 0
    assert settings(tmp_path) == {"granted": {"org.example.weather": ["network"]}}


def test_one_from_a_folder_is_linked_and_turned_on(command, tmp_path, monkeypatch):
    monkeypatch.setattr(command, "log", lambda name, follow=False: 0)
    folder = tmp_path / "work" / "counter"
    folder.mkdir(parents=True)
    (folder / "manifest.json").write_text(json.dumps({"id": "example.counter", "name": "Counter", "version": "1",
                                                      "api": 1, "exec": "counter.py", "permissions": {}}))
    assert command.main(["dev", str(folder)]) == 0
    link = tmp_path / "data" / "shapebit" / "extensions" / "example.counter"
    assert link.is_symlink() and link.resolve() == folder
    assert "example.counter" in settings(tmp_path)["on"]
