"""The wallpapers: every picture in backgrounds/ is one to choose, named by
its file name, Four Seasons is the one by default, and the login screen and the
shell keep the person's choice in one place."""

import json
import re

import pytest

from testkit import package_dir

HERE = package_dir(__file__)
PRESETS = (HERE / "Wallpaper/Presets.qml").read_text()


# The repository wallpapers' own files beside the pictures.
METADATA = {"README.md", "REUSE.toml", "LICENSES", ".git"}


def backgrounds():
    """The submodule of the pictures (README.md), checked out."""
    folder = HERE / "backgrounds"
    if not (folder / "REUSE.toml").is_file():
        pytest.skip("needs the pictures: git submodule update --init")
    return [p for p in folder.iterdir() if p.name not in METADATA]


def test_backgrounds_are_named_for_their_titles():
    # Its title is its file name's words (Presets.qml, title). Folders,
    # adaptive wallpapers, have a test of their own.
    for picture in backgrounds():
        if picture.is_file():
            assert re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*\.(png|jpg|jpeg)", picture.name), picture.name


def vocabulary():
    """The words of adaptive.js's criteria."""
    source = (HERE / "Wallpaper/adaptive.js").read_text()
    return {word for words in re.findall(r"words: \[([^\]]*)\]", source) for word in re.findall(r'"([\w-]+)"', words)}


def test_adaptive_wallpapers_name_their_pictures_in_its_words():
    # A word that is not one of them would be passed over without a word.
    words = vocabulary()
    assert {"spring", "summer", "autumn", "winter", "day", "night", "europe", "north-america"} <= words
    for folder in (p for p in backgrounds() if p.is_dir()):
        assert re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", folder.name), folder.name
        pictures = [p for p in folder.iterdir() if p.suffix in {".png", ".jpg", ".jpeg"}]
        assert pictures, f"{folder.name} has no pictures"
        for picture in pictures:
            # Each word, or two, such as north-america, one of them.
            rest = "-" + picture.stem + "-"
            for word in sorted(words, key=len, reverse=True):
                rest = rest.replace("-" + word + "-", "-")
            assert rest == "-", f"{folder.name}/{picture.name}"


def test_default_is_four_seasons_and_pebbles_takes_any_place():
    assert 'readonly property string standard: "four-seasons"' in PRESETS
    assert any(p.name == "four-seasons" for p in backgrounds())
    assert json.loads((HERE / "defaults.json").read_text())["wallpaper"] == "four-seasons"
    # The original, a PNG, which the system has as a JPEG (pictures/build.py).
    assert 'readonly property string fallback: "pebbles.jpg"' in PRESETS
    assert (HERE / "backgrounds/pebbles.png").is_file()


def test_four_seasons_has_every_season_by_day_and_night_of_every_place():
    # Each continent and each area (adaptive.js).
    places = ("africa", "asia", "australia", "europe", "north-america", "south-america", "north", "desert", "tropics")
    expected = {f"{place}-{season}-{time}" for place in places
                for season in ("spring", "summer", "autumn", "winter") for time in ("day", "night")}
    backgrounds()
    assert {p.stem for p in (HERE / "backgrounds/four-seasons").glob("*.png")} == expected


def test_installer_shows_pebbles():
    backgrounds()
    assert 'readonly property string installer: "pebbles.jpg"' in PRESETS
    assert (HERE / "backgrounds/pebbles.png").is_file()


def test_gradients_are_not_file_names():
    body = re.search(r"readonly property var gradients: \(\{(.*?)\}\)", PRESETS, re.S)[1]
    names = re.findall(r'^\s*"([^"]+)":', body, re.M)
    assert names and not any("." in name for name in names)


def test_shell_and_login_screen_keep_the_choice_in_one_folder():
    # The shell writes wallpaper.json where Choice.qml reads it.
    settings = (HERE / "shell/WallpaperSettings.qml").read_text()
    choice = (HERE / "Wallpaper/Choice.qml").read_text()
    assert "Backgrounds.Presets.choices" in settings and 'name: "wallpaper"' in settings
    assert 'Presets.choices + "/" + user' in choice and '"/wallpaper.json"' in choice
    assert 'readonly property string choices: "/var/lib/wallpaper"' in PRESETS
    tmpfiles = (HERE / "choices/wallpaper.tmpfiles").read_text()
    assert "d /var/lib/wallpaper 0755 root root" in tmpfiles
