"""The system's colors (packages/colors/colors.toml): the QML
module's values are generated from them and up to date, what cannot read them
keeps copies that match, the parts that use QML name no color of their own,
and the accent reads where it is used. The other packages' files are read
beside this one (sibling), so those tests skip where colors is alone."""

import ast
import importlib.util
import json
import math
import re

import pytest
from testkit import package_dir, sibling

HERE = package_dir(__file__)

spec = importlib.util.spec_from_file_location("colors", HERE / "generate.py")
colors = importlib.util.module_from_spec(spec)
spec.loader.exec_module(colors)

TABLE = colors.load()
NAMED = colors.colors(TABLE)
ACCENTS = TABLE["accents"]
PRESETS = list(ACCENTS["presets"])


def read(path):
    """A file of a package, as packages/NAME/PATH: this one's, or one beside it."""
    _, name, rest = path.split("/", 2)
    return ((HERE if name == "colors" else sibling(name, __file__)) / rest).read_text()


def accent_ink(l, c, h):
    """Colors.accentInk: lighter, with chroma as high as the screen allows."""
    lightness = ACCENTS["ink"]
    while c > 0 and not all(-0.0001 <= x <= 1.0001 for x in colors.linear(lightness, c, h)):
        c -= 0.005
    return colors.oklch(lightness, max(0, c), h)


def contrast(one, other):
    """The WCAG contrast ratio of two "#rrggbb" colors."""
    def luminance(color):
        rgb = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        rgb = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in rgb]
        return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]
    high, low = sorted([luminance(one), luminance(other)], reverse=True)
    return (high + 0.05) / (low + 0.05)


def test_qml_values_are_generated_from_the_colors():
    assert colors.main(["--check"]) == 0, "run `make colors`"


def test_roles_name_colors_that_exist():
    for surface, roles in TABLE["roles"].items():
        for role, value in roles.items():
            name = value if isinstance(value, str) else value["color"]
            assert name in NAMED, f"{surface}.{role}: {name}"


def test_no_name_reads_as_a_signal_handler():
    # In QML, `onAccent: "#fff"` sets no property: it is the handler of a
    # signal `accent`, so the role stayed black in the shell.
    names = [*NAMED, *(role for roles in TABLE["roles"].values() for role in roles)]
    assert not [name for name in names if re.match(r"on[A-Z]", name)]


def test_roles_are_the_ones_qml_declares():
    declared = set(re.findall(r"property color (\w+)", read("packages/colors/Colors/Roles.qml")))
    for surface, roles in TABLE["roles"].items():
        assert set(roles) <= declared, surface


def test_default_accent_is_the_brand_violet():
    assert ACCENTS["default"] == "Violet"
    assert colors.oklch(*ACCENTS["presets"]["Violet"]) == NAMED["violet"] == "#5b2fd6"


def test_shell_defaults_to_the_default_accent():
    assert json.loads(read("packages/shell/defaults.json"))["accent"] == ACCENTS["default"]


def test_portal_computes_colors_as_the_generator_does():
    # The portal reads the accents from the colors at run time, and computes
    # the accent from OKLCH in a copy of the same function.
    tree = ast.parse(read("packages/portal/backend/portal"))
    function = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "oklch")
    scope = {"math": math}
    exec(compile(ast.Module([function], []), "portal", "exec"), scope)
    for values in [*ACCENTS["presets"].values(), [*ACCENTS["custom"], 25]]:
        rgb = scope["oklch"](*values)
        assert "#" + "".join(f"{round(255 * x):02x}" for x in rgb) == colors.oklch(*values)


def test_boot_splash_has_the_colors():
    splash = dict(re.findall(r"^(\w+)=0x([0-9a-f]{6})$",
                             read("packages/splash/plymouth/boot.plymouth"), re.M))
    assert "#" + splash["BackgroundStartColor"] == NAMED["night"]
    assert "#" + splash["BackgroundEndColor"] == NAMED["night"]
    assert "#" + splash["ProgressBarBackgroundColor"] == NAMED["nightTrack"]
    assert "#" + splash["ProgressBarForegroundColor"] == NAMED["grey0"]


def test_console_background_is_night():
    kargs = read("packages/splash/30-splash.toml")
    channels = {name: re.search(rf"vt\.default_{name}=0x([0-9a-f]{{2}})", kargs)[1] for name in ("red", "grn", "blu")}
    assert "#" + channels["red"] + channels["grn"] + channels["blu"] == NAMED["night"]


def test_compositor_has_the_colors():
    compositor = read("packages/windows/compositor/hyprland.lua")
    assert f'background_color         = "rgb({NAMED["night"][1:]})"' in compositor
    edge = f'"rgba({NAMED["windowEdge"][1:]}7a)"'
    assert f"active_border = {edge}, inactive_border = {edge}" in compositor


def test_marks_on_the_wallpaper_read_on_its_lightest_and_darkest():
    light, dark = colors.roles(TABLE, "overLight"), colors.roles(TABLE, "overDark")
    for role in ("textStrong", "textBody"):
        assert contrast(light[role], NAMED["grey0"]) >= 4.5, role
        assert contrast(dark[role], NAMED["black"]) >= 4.5, role


def test_marks_on_the_wallpaper_read_where_they_change():
    # Where dark marks start to read better than light ones (Wallpaper's
    # tone.js), both still read as icons and large text do: 3 to 1.
    def grey(level):
        return "#" + f"{level:02x}" * 3
    light, dark = colors.roles(TABLE, "overLight")["textBody"], colors.roles(TABLE, "overDark")["textBody"]
    change = next(grey(v) for v in range(256) if contrast(light, grey(v)) > contrast(dark, grey(v)))
    assert contrast(light, change) >= 3 and contrast(dark, change) >= 3


@pytest.mark.parametrize("name", PRESETS)
def test_light_text_reads_on_each_accent(name):
    assert contrast(colors.oklch(*ACCENTS["presets"][name]), NAMED["grey0"]) >= 4.5


@pytest.mark.parametrize("name", PRESETS)
def test_accent_text_reads_on_night(name):
    assert contrast(accent_ink(*ACCENTS["presets"][name]), NAMED["night"]) >= 4.5


@pytest.mark.parametrize("hue", range(0, 360, 15))
def test_accent_text_reads_on_night_for_every_custom_hue(hue):
    assert contrast(accent_ink(*ACCENTS["custom"], hue), NAMED["night"]) >= 4.5


def themed():
    """Every QML file that takes its colors from Colors, by way of its
    Theme.qml, relative to its package's folder; not the QML tests (tst_*.qml),
    whose colors are data, nor artwork, whose colors are its own: the
    wallpapers."""
    shell, login, installer = (sibling(name, __file__) for name in ("shell", "login", "installer"))
    return [*sorted(p for p in shell.rglob("*.qml") if not p.name.startswith("tst_")
                    and "quickshell/wallpaper" not in p.relative_to(shell).as_posix()),
            *sorted((login / "theme").glob("*.qml")),
            *sorted((installer / "ui/qml").glob("*.qml"))]


# A color written out: hex, rgba, OKLCH with numbers, or a named color.
LITERAL = re.compile(r'"#[0-9a-fA-F]{3,8}"|Qt\.(rgba|hsla|hsva)\(|oklch\(\s*[\d.]|"(white|black|red|green|blue|gray|grey)"')


def test_qml_names_no_color_of_its_own():
    found = [f"{path.relative_to(HERE.parent)}:{number}: {line.strip()}"
             for path in themed()
             for number, line in enumerate(path.read_text().splitlines(), 1)
             if LITERAL.search(line) and not line.lstrip().startswith("//")]
    assert not found, "Take colors from Theme, which takes them from Colors:\n" + "\n".join(found)


def over(color, behind):
    """A "#aarrggbb" or "#rrggbb" color laid over an opaque one, as "#rrggbb"."""
    if len(color) == 7:
        return color
    alpha = int(color[1:3], 16) / 255
    top, under = color[3:], behind[1:]
    return "#" + "".join(f"{round(alpha * int(top[i:i + 2], 16) + (1 - alpha) * int(under[i:i + 2], 16)):02x}"
                         for i in (0, 2, 4))


def test_light_and_dark_have_the_same_roles():
    # The appearance swaps one set for the other (Theme.scheme, Theme.popover).
    roles = TABLE["roles"]
    assert set(roles["light"]) <= set(roles["dark"])
    assert set(roles["popoverLight"]) == set(roles["popoverDark"])


@pytest.mark.parametrize("surface, behind", [("popoverLight", "grey0"), ("popoverDark", "night")])
def test_popover_text_reads_on_its_glass(surface, behind):
    # The glass is nearly opaque; what shows through it is at most the
    # wallpaper, here the lightest or the darkest of it.
    roles = colors.roles(TABLE, surface)
    for glass in ("glassTop", "glassBottom"):
        under = over(roles[glass], NAMED[behind])
        for role in ("textStrong", "textBody", "textMuted", "textFaint"):
            assert contrast(over(roles[role], under), under) >= 4.5, (glass, role)


def test_window_text_reads_on_dark_surfaces():
    roles = colors.roles(TABLE, "dark")
    under = over(roles["surface"], NAMED["night"])
    for role in ("textStrong", "textBody", "textSoft", "textMuted"):
        assert contrast(over(roles[role], under), under) >= 4.5, role


@pytest.mark.parametrize("name", PRESETS)
def test_text_reads_on_the_deep_accent_tint(name):
    hue = ACCENTS["presets"][name][2]
    tint = colors.oklch(*ACCENTS["softDark"], hue)
    assert contrast(NAMED["lavender50"], tint) >= 4.5


def test_no_set_of_roles_has_a_colors_name():
    # Both are properties of Colors: a set named as a color, such as night,
    # declared it twice, and the shell did not load.
    assert not set(TABLE["roles"]) & set(NAMED)
