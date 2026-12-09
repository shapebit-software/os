"""What the compositor tells the shell of the Super key (shortcuts.lua), run
by Lua against a made-up Hyprland: a tap is "super-down" then "super-up", also
when an input method sends each key a second time."""

import json
import shutil
import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

SHORTCUTS = package_dir(__file__) / "compositor" / "shortcuts.lua"

# A Hyprland that records the events the configuration dispatches and keeps
# its key hook; every other call does nothing.
FAKE = """
local sent, hook = {}, nil
local function anything() return setmetatable({}, { __index = function() return anything() end, __call = anything }) end
hl = anything()
hl.dsp = anything()
hl.dsp.event = function(name) return { event = name } end
hl.dispatch = function(what) if type(what) == "table" and what.event then sent[#sent + 1] = what.event end end
hl.on = function(name, fn) if name == "input.keyboard.key" then hook = fn end end
dofile(arg[1])
for pair in arg[2]:gmatch("[^,]+") do
    local code, state = pair:match("(%d+) (%d)")
    hook(tonumber(code), 0, tonumber(state))
end
io.write("[" .. table.concat((function() local q = {} for i, e in ipairs(sent) do q[i] = string.format("%q", e) end return q end)(), ",") .. "]")
"""


def told(tmp_path, keys):
    """What the shell is told, for KEYS as "code state" pairs."""
    lua = shutil.which("lua")
    if not lua:
        pytest.skip("needs lua")
    fake = tmp_path / "fake.lua"
    fake.write_text(FAKE)
    done = subprocess.run([lua, fake, SHORTCUTS, ",".join(keys)], capture_output=True, text=True, check=True)
    return [e.removeprefix("shortcut ") for e in json.loads(done.stdout)]


@pytest.mark.parametrize("keys", [
    ["133 1", "133 0"],
    # Fcitx5 with a text field focused: each key twice (the e2e run's log).
    ["133 1", "133 1", "133 0", "133 0"],
])
def test_super_alone_is_a_tap(tmp_path, keys):
    assert told(tmp_path, keys) == ["super-down", "super-up"]


def test_super_with_another_key_is_a_shortcut_also_through_an_input_method(tmp_path):
    keys = ["133 1", "133 1", "24 1", "24 1", "24 0", "24 0", "133 0", "133 0"]
    assert told(tmp_path, keys) == ["super-down", "super-other"]
