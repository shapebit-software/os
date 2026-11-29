"""Every shortcut that the compositor sends the shell, its own (src/shortcuts.lua)
and features' (FEATURE/src/shortcuts.lua, in shortcuts.d), is one that the
shell answers (shell/src/services/Shortcuts.qml) or a feature does (its
feature.qml's shortcuts)."""

import re

from testing import package_dir, sibling

# What a binding sends: shell("NAME"), shortcuts.shell("NAME"), switch("NAME").
SENT = re.compile(r'\b(?:shell|switch)\("([a-z-]+)"\)')
# Events sent without a binding, such as Super alone.
EVENT = re.compile(r'hl\.dispatch\(shell\("([a-z-]+)"\)\)')
# What the shell answers: a case of Shortcuts.qml's run.
CASE = re.compile(r'case "([a-z-]+)":')
# What a feature answers: the keys of its feature.qml's shortcuts.
FEATURE_SHORTCUTS = re.compile(r"shortcuts: \(\{(.*?)\}\)", re.S)
KEY = re.compile(r'"([a-z-]+)":')


def sent(text):
    return set(SENT.findall(text)) | set(EVENT.findall(text))


def test_every_shortcut_is_answered():
    windows = package_dir(__file__)
    shell = sibling("shell", __file__)
    packages = windows.parent
    names = sent((windows / "src" / "shortcuts.lua").read_text())
    for dropin in packages.glob("*/src/shortcuts.lua"):
        if dropin.parent.parent != windows:
            names |= sent(dropin.read_text())
    answered = set(CASE.findall((shell / "src" / "services" / "Shortcuts.qml").read_text()))
    for feature in packages.glob("*/src/feature.qml"):
        for block in FEATURE_SHORTCUTS.findall(feature.read_text()):
            answered |= set(KEY.findall(block))
    assert names, "no shortcuts found"
    assert names <= answered, f"shortcuts no one answers: {sorted(names - answered)}"
