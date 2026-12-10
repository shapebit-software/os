"""shots.py: the surfaces chosen by name or its start, and the hidden home's
settings, kept with the person's own."""

import json

import pytest

import shots


def test_surfaces_are_chosen_by_name_or_its_start():
    assert shots.chosen(["desktop"]) == ["desktop"]
    assert shots.chosen(["panel-so"]) == ["panel-sound"]
    assert "settings-language" in shots.chosen(["settings"])
    assert shots.SURFACES["page-keyboards"][0] == [("settings", "keyboard/keyboards")]
    assert shots.chosen([]) == list(shots.SURFACES)
    with pytest.raises(SystemExit):
        shots.chosen(["nothing"])


def test_the_hidden_home_never_locks_and_keeps_its_other_settings(tmp_path):
    folder = tmp_path / ".config" / "shapebit"
    folder.mkdir(parents=True)
    (folder / "lock.json").write_text(json.dumps({"autolock": "1 min", "other": 1}))
    shots.prepare(tmp_path)
    lock = json.loads((folder / "lock.json").read_text())
    assert lock["autolock"] == "Never" and lock["other"] == 1
    assert json.loads((folder / "welcome.json").read_text())["welcomed"] is True
