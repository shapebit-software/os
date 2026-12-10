"""theme-import: the person's own themes, added to their folder with their
JSON, listed with ShapeBit's and the system's, and removed; what is not a
theme, too large, named as ShapeBit's, or hard to read, refused, saying why."""

import importlib.machinery
import importlib.util
import json
import re

import pytest

pytest.importorskip("jsonschema")

from testkit import package_dir  # noqa: E402

HERE = package_dir(__file__)
loader = importlib.machinery.SourceFileLoader("theme_import", str(HERE / "importing/theme-import"))
spec = importlib.util.spec_from_loader("theme_import", loader)
importer = importlib.util.module_from_spec(spec)
loader.exec_module(importer)

SAND = """version = 1
title = "Sand"
kind = "light"

[colors]
sand = "#f3ead8"

[window]
background = "sand"
"""


@pytest.fixture
def home(tmp_path, monkeypatch):
    """The person's data folder, and a system with no themes of packages."""
    monkeypatch.setenv("XDG_DATA_HOME", str(tmp_path / "data"))
    monkeypatch.setattr(importer.resolve, "SYSTEM", tmp_path / "system")
    return tmp_path / "data" / "shapebit" / "themes"


def theme(tmp_path, name, text):
    path = tmp_path / name
    path.write_text(text)
    return path


def test_a_theme_is_kept_with_its_resolved_colors(home, tmp_path):
    assert importer.add(theme(tmp_path, "My Sand.toml", SAND)) == {"id": "my-sand"}
    resolved = json.loads((home / "my-sand.json").read_text())
    assert resolved["kind"] == "light"
    assert resolved["window"]["background"] == "#f3ead8"
    assert resolved["window"]["textStrong"]
    assert (home / "my-sand.toml").read_text() == SAND


def test_adding_it_again_replaces_it(home, tmp_path):
    importer.add(theme(tmp_path, "sand.toml", SAND))
    importer.add(theme(tmp_path, "sand.toml", SAND.replace("#f3ead8", "#efe4cf")))
    assert json.loads((home / "sand.json").read_text())["window"]["background"] == "#efe4cf"


def test_a_theme_may_extend_one_of_the_persons_own(home, tmp_path):
    importer.add(theme(tmp_path, "sand.toml", SAND))
    importer.add(theme(tmp_path, "dune.toml", 'version = 1\ntitle = "Dune"\nkind = "light"\nextends = "sand"\n'))
    assert json.loads((home / "dune.json").read_text())["window"]["background"] == "#f3ead8"


@pytest.mark.parametrize("name, text, why", [
    ("sand.txt", SAND, "is a .toml file"),
    ("sand.toml", SAND + "#" * importer.LIMIT, "larger than a theme can be"),
    ("ShapeBit Light.toml", SAND, "named as ShapeBit's own"),
    ("sand.toml", SAND.replace('"sand"\n', '"dust"\n'), "no color named dust"),
    ("sand.toml", SAND.replace("kind = \"light\"", "kind = \"dusk\""), "kind"),
    ("sand.toml", SAND + 'textStrong = "#f0f0f0"\n', "hard to read: window.textStrong on window.surface"),
])
def test_what_is_not_a_good_theme_is_refused_saying_why(home, tmp_path, name, text, why):
    with pytest.raises(importer.Refused, match=why):
        importer.add(theme(tmp_path, name, text))
    assert not home.exists() or not list(home.iterdir())


def test_a_theme_of_the_system_keeps_its_name(home, tmp_path):
    system = tmp_path / "system"
    system.mkdir()
    (system / "sand.json").write_text(json.dumps({"id": "sand", "title": "Sand", "kind": "light"}))
    with pytest.raises(importer.Refused, match="A theme of the system is named sand"):
        importer.add(theme(tmp_path, "sand.toml", SAND))


def test_the_list_has_shapebits_the_systems_and_the_persons_but_night_and_contrast(home, tmp_path):
    system = tmp_path / "system"
    system.mkdir()
    (system / "dusk.json").write_text(json.dumps({"id": "dusk", "title": "Dusk", "kind": "dark"}))
    (system / "palette.json").write_text("{}")
    importer.add(theme(tmp_path, "sand.toml", SAND))
    found = importer.listed()["themes"]
    assert [(t["id"], t["kind"], t["origin"]) for t in found] == [
        ("shapebit-dark", "dark", "shapebit"), ("shapebit-light", "light", "shapebit"),
        ("dusk", "dark", "system"), ("sand", "light", "mine")]


def test_only_ones_own_are_removed(home, tmp_path):
    importer.add(theme(tmp_path, "sand.toml", SAND))
    assert importer.remove("sand") == {"id": "sand"}
    assert not list(home.iterdir())
    with pytest.raises(importer.Refused, match="not one of your themes"):
        importer.remove("shapebit-light")


def test_it_says_what_came_of_it_in_one_line_of_json(home, tmp_path, capsys):
    assert importer.main(["add", str(theme(tmp_path, "sand.txt", SAND))]) == 1
    assert json.loads(capsys.readouterr().out) == {"error": "A theme is a .toml file"}


def test_the_guides_example_is_a_theme_as_written(home, tmp_path):
    # guide/Themes.md, for people who make themes; not where themes is alone.
    guide = HERE.parents[1] / "guide" / "Themes.md"
    if not guide.is_file():
        pytest.skip("guide/ is not beside packages/")
    example = re.search(r"```toml\n(.*?)```", guide.read_text(), re.S)[1]
    assert importer.add(theme(tmp_path, "sand.toml", example)) == {"id": "sand"}
