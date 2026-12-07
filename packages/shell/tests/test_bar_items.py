"""The items on the bars, the shell's and every extension's (BarItem.qml):
their text and icons are their bar's roles over the wallpaper
(wallpaperRoles), dark over a light one, not the light marks that suit only a
dark one, as when the dock's clock and tray kept white glass on a light
wallpaper."""

import re

import pytest
from testkit import package_dir

PACKAGES = package_dir(__file__).parent
# The marks that suit only a dark wallpaper.
DARK_ONLY = re.compile(r"Theme\.(text|textBright|map\w+)\b(?!\w)|Theme\.(sheen|shade)\(")


def bar_items():
    """Every QML file whose root is a bar item."""
    if not (PACKAGES / "shell").is_dir():
        pytest.skip("needs the packages beside the shell")
    return sorted(p for p in PACKAGES.glob("*/**/*.qml")
                  if re.search(r"^(BarButton|BarItem) \{", p.read_text(), re.M))


def test_there_are_bar_items():
    assert len(bar_items()) > 10


def test_bar_items_draw_with_their_bars_roles():
    wrong = []
    for path in bar_items():
        for number, line in enumerate(path.read_text().splitlines(), 1):
            code = line.split("//")[0]
            # A stacked tray icon is on a white card of its own.
            if DARK_ONLY.search(code) and "Tray.stacked" not in code:
                wrong.append(f"{path.relative_to(PACKAGES)}:{number}: {line.strip()}")
    assert not wrong, "use the bar's wallpaperRoles:\n" + "\n".join(wrong)
