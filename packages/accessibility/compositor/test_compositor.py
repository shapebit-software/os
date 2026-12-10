"""What the compositor loads of accessibility (compositor.lua, login.lua):
the plugin is allowed by a rule whose regular expression, as Hyprland reads
it, matches the path it is loaded from, so that the session's compositor,
which asks before it loads a plugin, does not ask, as it once did when the
rule escaped the dot the Lua way."""

import re

import pytest
from testkit import package_dir

HERE = package_dir(__file__)


def lua_string(text):
    """A Lua string literal's value, of the few escapes used here."""
    return text.replace("\\\\", "\\")


@pytest.mark.parametrize("name", ["compositor/compositor.lua", "compositor/login.lua"])
def test_the_plugin_is_allowed_where_it_is_loaded(name):
    text = (HERE / name).read_text()
    rule = re.search(r'hl\.permission\(\{ binary = "((?:[^"\\]|\\.)*)", type = "plugin", mode = "allow" \}\)', text)
    path = re.search(r'hl\.plugin\.load\("([^"]+)"\)', text)
    assert rule and path
    assert re.fullmatch(lua_string(rule.group(1)), path.group(1))
    assert path.group(1) == "/usr/lib64/shapebit/accessibility.so"
