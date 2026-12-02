"""The wallpapers: those of the repository wallpapers (backgrounds/) pass the
build's checks, Four Seasons is the one by default and complete, Pebbles
takes any place and the installer's, and the login screen and the shell keep
the person's choice in one place."""

import importlib.util
import json

import pytest

from testkit import package_dir

HERE = package_dir(__file__)
PRESETS = (HERE / "Wallpaper/Presets.qml").read_text()
SCHEMA = json.loads((HERE / "manifest/wallpaper-1.schema.json").read_text())


def build():
    """The build (pictures/build.py), which needs its libraries."""
    pytest.importorskip("PIL")
    pytest.importorskip("jsonschema")
    spec = importlib.util.spec_from_file_location("build", HERE / "pictures/build.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def wallpapers():
    """The repository wallpapers (README.md), checked as the build checks it."""
    if not (HERE / "backgrounds/LICENSE").is_file():
        pytest.skip("needs the wallpapers: git submodule update --init")
    return build().check(HERE / "backgrounds")


def test_the_wallpapers_pass_the_builds_checks():
    index = wallpapers()
    assert index["pictures"] and index["adaptive"]


def test_default_is_four_seasons_and_complete():
    assert 'readonly property string standard: "four-seasons"' in PRESETS
    assert json.loads((HERE / "defaults.json").read_text())["wallpaper"] == "four-seasons"
    four = wallpapers()["adaptive"]["four-seasons"]
    # Each continent and each area, by each season, by day and night.
    assert len(four["states"]) == 9 * 4 * 2
    assert four["title"] == "Four Seasons"


def test_pebbles_takes_any_place_and_is_the_installers():
    assert 'readonly property string fallback: "pebbles.jpg"' in PRESETS
    assert 'readonly property string installer: "pebbles.jpg"' in PRESETS
    assert wallpapers()["pictures"]["pebbles"]["file"] == "pebbles.jpg"


def test_the_schema_and_the_build_have_the_same_words():
    when = SCHEMA["$defs"]["when"]["properties"]
    words = build().manifest.WORDS
    for key in ("season", "time", "continent", "area"):
        assert when[key]["enum"] == words[key], key


def test_shell_and_login_screen_keep_the_choice_in_one_folder():
    # The shell writes wallpaper.json where Choice.qml reads it.
    settings = (HERE / "shell/WallpaperSettings.qml").read_text()
    choice = (HERE / "Wallpaper/Choice.qml").read_text()
    assert "Backgrounds.Presets.choices" in settings and 'name: "wallpaper"' in settings
    assert 'Presets.choices + "/" + user' in choice and '"/wallpaper.json"' in choice
    assert 'readonly property string choices: "/var/lib/wallpaper"' in PRESETS
    tmpfiles = (HERE / "choices/wallpaper.tmpfiles").read_text()
    assert "d /var/lib/wallpaper 0755 root root" in tmpfiles
