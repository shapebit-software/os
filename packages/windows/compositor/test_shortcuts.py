"""Every shortcut that the compositor sends the shell, its own (compositor/shortcuts.lua)
and extensions' (NAME/shortcuts.lua, in shortcuts.d), is one that the
shell answers (shell/quickshell/services/compositor/Shortcuts.qml) or an extension does (its
extension.qml's shortcuts)."""

import re

from testkit import package_dir, sibling

# What a binding sends: shell("NAME"), shortcuts.shell("NAME"), switch("NAME").
SENT = re.compile(r'\b(?:shell|switch)\("([a-z-]+)"\)')
# Events sent without a binding, such as Super alone.
EVENT = re.compile(r'hl\.dispatch\(shell\("([a-z-]+)"\)\)')
# What the shell answers: a case of Shortcuts.qml's run.
CASE = re.compile(r'case "([a-z-]+)":')
# What an extension answers: the keys of its extension.qml's shortcuts.
EXTENSION_SHORTCUTS = re.compile(r"shortcuts: \(\{(.*?)\}\)", re.S)
KEY = re.compile(r'"([a-z-]+)":')


def sent(text):
    return set(SENT.findall(text)) | set(EVENT.findall(text))


def test_every_shortcut_is_answered():
    windows = package_dir(__file__)
    shell = sibling("shell", __file__)
    packages = windows.parent
    names = sent((windows / "compositor" / "shortcuts.lua").read_text())
    for dropin in packages.glob("*/shortcuts.lua"):
        names |= sent(dropin.read_text())
    answered = set(CASE.findall((shell / "quickshell" / "services" / "compositor" / "Shortcuts.qml").read_text()))
    for extension in packages.glob("*/**/extension.qml"):
        for block in EXTENSION_SHORTCUTS.findall(extension.read_text()):
            answered |= set(KEY.findall(block))
    assert names, "no shortcuts found"
    assert names <= answered, f"shortcuts no one answers: {sorted(names - answered)}"
