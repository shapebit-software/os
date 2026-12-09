"""What the keyboard and a screen reader reach, in the shell and every
extension (README's Accessibility): whatever answers a click is an item with
an accessible role that the keyboard reaches too (activeFocusOnTab), or says why a pointer
alone uses it and what does the same without one, in a comment above its
handler that starts "Pointer only:"; and the shell's text and animations
follow Settings > Accessibility, through Theme.fontSize and Theme.duration."""

import re

import pytest
from testkit import package_dir

PACKAGES = package_dir(__file__).parent
# What answers a click, at the start of its line.
HANDLER = re.compile(r"^(\s*)(TapHandler|MouseArea)\s*\{")
OPENS = re.compile(r"^(\s*)[\w.]+(\s*:\s*[\w.]+)?\s*\{\s*$|^(\s*)component \w+:\s*[\w.]+\s*\{\s*$")
# QML of the shell and its extensions: what imports the shell's services.
# The login screen and the installer are apps of their own.
SHELL_QML = re.compile(r"^import qs\.services\s*$", re.M)


# Press fills the item that holds it (controls/Press.qml).
PRESS = re.compile(r"^(\s*)Press\s*\{")
POSITIONER = re.compile(r"^\s*(Column|Row|Grid|Flow)\s*\{")


def shell_qml():
    if not (PACKAGES / "shell").is_dir():
        pytest.skip("needs the packages beside the shell")
    return sorted(p for p in PACKAGES.glob("*/**/*.qml")
                  if not p.name.startswith("tst_") and SHELL_QML.search(p.read_text()))


def enclosing(lines, at, indent):
    """The line where the item that holds the line `at` opens, and its own
    properties' indent."""
    for i in range(at - 1, -1, -1):
        match = OPENS.match(lines[i])
        if match:
            own = len(lines[i]) - len(lines[i].lstrip())
            if own < indent:
                return i, own + 4
    return 0, 0


def is_accessible(lines, start, indent):
    """Whether the item opening at `start` declares, among its own
    properties at `indent`, a role and that the keyboard reaches it; a list's
    item or a menu's is reached through its list, which takes the arrows."""
    role = focus = False
    for line in lines[start + 1:]:
        stripped = line.strip()
        current = len(line) - len(line.lstrip())
        if stripped and current < indent:
            break
        if current != indent:
            continue
        if stripped.startswith("Accessible.ignored: true"):
            return True
        if stripped.startswith("Accessible.role:"):
            role = True
            focus = focus or re.search(r"Accessible\.(ListItem|MenuItem)\b", stripped) is not None
        if stripped.startswith(("activeFocusOnTab:", "focus:")):
            focus = True
    return role and focus


def explained(lines, at):
    """Whether comments right above the handler say "Pointer only:"."""
    i = at - 1
    while i >= 0 and lines[i].strip().startswith("//"):
        if "Pointer only:" in lines[i]:
            return True
        i -= 1
    return False


def unreachable_at(path):
    """The lines, from 0, of the handlers that nothing reaches but a pointer."""
    lines = path.read_text().splitlines()
    found = []
    for at, line in enumerate(lines):
        match = HANDLER.match(line)
        if match and not is_accessible(lines, *enclosing(lines, at, len(match.group(1)))) \
                and not explained(lines, at):
            found.append(at)
    return found


def test_there_is_shell_qml():
    assert len(shell_qml()) > 50


def test_what_answers_a_click_is_reached_without_a_pointer():
    found = [f"{path.relative_to(PACKAGES)}:{at + 1}" for path in shell_qml() for at in unreachable_at(path)]
    assert found == [], "give the item an Accessible.role and the keyboard, or say \"Pointer only:\" and why"


@pytest.mark.parametrize("what, pattern", [
    # A number alone; one times a scale, as the lock screen's unit, scales.
    ("text", r"pixelSize:\s*\d+(\.\d+)?\s*($|[;}])"),
    ("animation", r"\bduration:\s*\d+\s*($|[;}])"),
])
def test_text_and_motion_follow_the_accessibility_settings(what, pattern):
    found = [f"{p.relative_to(PACKAGES)}:{n}" for p in shell_qml()
             for n, line in enumerate(p.read_text().splitlines(), 1) if re.search(pattern, line)]
    assert found == [], f"{what} sizes go through Theme.fontSize and durations through Theme.duration"



@pytest.mark.parametrize("text, reachable", [
    ("Rectangle {\n    TapHandler {\n    }\n}\n", False),
    ("Rectangle {\n    Accessible.role: Accessible.Button\n    TapHandler {\n    }\n}\n", False),
    ("Rectangle {\n    activeFocusOnTab: true\n    Accessible.role: Accessible.Button\n    TapHandler {\n    }\n}\n", True),
    ("Rectangle {\n    // Pointer only: Escape does the same.\n    TapHandler {\n    }\n}\n", True),
    ("Rectangle {\n    Item {\n        Accessible.role: Accessible.Button\n    }\n    TapHandler {\n    }\n}\n", False),
])
def test_an_item_is_reachable_by_its_own_role_or_a_reason(tmp_path, text, reachable):
    path = tmp_path / "Item.qml"
    path.write_text(text)
    assert (unreachable_at(path) == []) == reachable


def pressed_positioners(path):
    """Where Press is in a Column, Row, Grid or Flow, which then positions
    nothing: the layout menu showed empty so."""
    lines = path.read_text().splitlines()
    found = []
    for n, line in enumerate(lines):
        match = PRESS.match(line)
        if match:
            start, _ = enclosing(lines, n, len(match.group(1)))
            if POSITIONER.match(lines[start]):
                found.append(f"{path.relative_to(path.parents[2])}:{n + 1}")
    return found


def test_press_fills_an_item_not_a_positioner():
    assert [at for p in shell_qml() for at in pressed_positioners(p)] == []


@pytest.mark.parametrize("text, wrong", [
    ("Column {\n    Text {\n    }\n    Press {\n    }\n}\n", True),
    ("Item {\n    Column {\n    }\n    Press {\n    }\n}\n", False),
])
def test_press_in_a_positioner_is_found(tmp_path, text, wrong):
    path = tmp_path / "a" / "b" / "Item.qml"
    path.parent.mkdir(parents=True)
    path.write_text(text)
    assert (pressed_positioners(path) != []) == wrong
