"""The portal backend's fonts: GNOME's settings name roles (packages/fonts),
which Flatpak applications get as the families fontconfig finds for them."""

import ast
import subprocess
import types

from testkit import package_dir

SOURCE = (package_dir(__file__) / "backend/portal").read_text()


def concrete_font(matches):
    """The portal's concrete_font, with fc-match answering from MATCHES, by
    the pattern it is given, and the patterns it was given."""
    asked = []

    def run(command, **_):
        asked.append(command[-1])
        return types.SimpleNamespace(stdout=matches.get(command[-1], ""))

    tree = ast.parse(SOURCE)
    wanted = [node for node in tree.body if (isinstance(node, ast.FunctionDef) and node.name == "concrete_font")
              or (isinstance(node, ast.Assign) and getattr(node.targets[0], "id", "") == "FONT_ROLES")]
    fake = types.SimpleNamespace(run=run, TimeoutExpired=subprocess.TimeoutExpired)
    scope = {"subprocess": fake}
    exec(compile(ast.Module(wanted, []), "portal", "exec"), scope)
    return scope["concrete_font"], asked


def test_a_role_is_the_family_fontconfig_finds_with_its_size():
    concrete, asked = concrete_font({"system\\-ui": "IBM Plex Sans", "monospace": "IBM Plex Mono"})
    assert concrete("system-ui 11") == "IBM Plex Sans 11"
    assert concrete("monospace 10.5") == "IBM Plex Mono 10.5"
    # fc-match reads "a-b" as the family a at size b.
    assert asked == ["system\\-ui", "monospace"]


def test_a_family_is_kept_as_it_is():
    concrete, asked = concrete_font({})
    assert concrete("Adwaita Sans 11") == "Adwaita Sans 11"
    assert asked == []


def test_a_role_fontconfig_finds_nothing_for_is_kept():
    concrete, _ = concrete_font({})
    assert concrete("serif 12") == "serif 12"
