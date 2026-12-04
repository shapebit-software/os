"""The desktop's palette and themes (packages/themes): the resolved JSON is
up to date, themes are checked and extend one another, the QML module reads
them, what cannot read them keeps copies that match, the parts that use QML
name no color of their own, and text reads where it is drawn. The other
packages' files are read beside this one (sibling), so those tests skip
where themes is alone."""

import ast
import importlib.util
import json
import math
import os
import re
import shutil
import subprocess

import pytest
from testkit import package_dir, sibling

HERE = package_dir(__file__)

spec = importlib.util.spec_from_file_location("resolve", HERE / "format/resolve.py")
resolve = importlib.util.module_from_spec(spec)
spec.loader.exec_module(resolve)

PALETTE = resolve.load()
NAMED = resolve.colors(PALETTE)
ACCENTS = PALETTE["accents"]
PRESETS = list(ACCENTS["presets"])
THEMES = {path.stem: resolve.theme(path) for path in sorted((HERE / "builtin").glob("*.toml"))}
LIGHT, DARK, NIGHT = THEMES["shapebit-light"], THEMES["shapebit-dark"], THEMES["shapebit-night"]
ROLES = json.loads((HERE / "format/theme-1.schema.json").read_text())["$defs"]["roles"]["propertyNames"]["enum"]


def read(path):
    """A file of a package, as packages/NAME/PATH: this one's, or one beside it."""
    _, name, rest = path.split("/", 2)
    return ((HERE if name == "themes" else sibling(name, __file__)) / rest).read_text()


def accent_ink(l, c, h):
    """Themes.accentInk: lighter, with chroma as high as the screen allows."""
    lightness = ACCENTS["ink"]
    while c > 0 and not all(-0.0001 <= x <= 1.0001 for x in resolve.linear(lightness, c, h)):
        c -= 0.005
    return resolve.oklch(lightness, max(0, c), h)


contrast, over = resolve.contrast, resolve.over


def write(folder, name, text):
    path = folder / f"{name}.toml"
    path.write_text(text)
    return path


# The files

def test_json_is_resolved_from_the_toml():
    assert resolve.main(["--check"]) == 0, "run `make themes`"


def test_builtin_themes_are_themes_as_the_schema_says():
    jsonschema = pytest.importorskip("jsonschema")
    schema = json.loads((HERE / "format/theme-1.schema.json").read_text())
    for path in (HERE / "builtin").glob("*.toml"):
        jsonschema.validate(resolve.load(path), schema)


def test_the_schema_names_the_roles_that_qml_declares():
    declared = set(re.findall(r"property color (\w+)", read("packages/themes/Themes/Roles.qml")))
    assert set(ROLES) == declared


def test_no_name_reads_as_a_signal_handler():
    # In QML, `onAccent: "#fff"` sets no property: it is the handler of a
    # signal `accent`, so the role stayed black in the shell.
    assert not [name for name in [*NAMED, *ROLES] if re.match(r"on[A-Z]", name)]


# Extending

def test_a_theme_takes_what_it_leaves_out_from_shapebit_of_its_kind(tmp_path):
    path = write(tmp_path, "mine", 'version = 1\ntitle = "Mine"\nkind = "dark"\n[window]\nsurface = "#102030"\n')
    mine = resolve.theme(path, (tmp_path, HERE / "builtin"))
    assert mine["window"]["surface"] == "#102030"
    assert {**mine["window"], "surface": DARK["window"]["surface"]} == DARK["window"]
    assert mine["popover"] == DARK["popover"]
    assert mine["bar"] == DARK["bar"]


def test_a_theme_takes_what_it_leaves_out_from_the_theme_it_extends(tmp_path):
    write(tmp_path, "base", 'version = 1\ntitle = "Base"\nkind = "light"\n[colors]\nsand = "#e0d0b0"\n'
                            '[window]\nbackground = "sand"\n')
    path = write(tmp_path, "mine", 'version = 1\ntitle = "Mine"\nkind = "light"\nextends = "base"\n'
                                   '[window]\nline = { color = "grey900", alpha = 0.5 }\n')
    mine = resolve.theme(path, (tmp_path, HERE / "builtin"))
    assert mine["window"]["background"] == "#e0d0b0"
    assert mine["window"]["line"] == "#80" + NAMED["grey900"][1:]
    assert mine["window"]["surface"] == LIGHT["window"]["surface"]


@pytest.mark.parametrize("text, why", [
    ('version = 1\ntitle = "Mine"\nkind = "light"\n[window]\nsurface = "sand"\n', "no color named sand"),
    ('version = 1\ntitle = "Mine"\nkind = "light"\nextends = "nowhere"\n', "extends nowhere, which is no theme"),
    ('version = 1\ntitle = "Mine"\nkind = "light"\nextends = "mine"\n', "extends itself"),
    ('version = 1\ntitle = "Mine"\nkind = "light"\n[window\n', "not TOML"),
])
def test_a_theme_that_is_not_one_is_refused_saying_why(tmp_path, text, why):
    path = write(tmp_path, "mine", text)
    with pytest.raises(resolve.Invalid, match=why):
        resolve.theme(path, (tmp_path, HERE / "builtin"))


def test_a_theme_with_an_unknown_role_is_refused(tmp_path):
    pytest.importorskip("jsonschema")
    path = write(tmp_path, "mine", 'version = 1\ntitle = "Mine"\nkind = "light"\n[window]\nsurfac = "#ffffff"\n')
    with pytest.raises(resolve.Invalid, match="surfac"):
        resolve.theme(path, (tmp_path, HERE / "builtin"))


# The themes' colors

def test_light_and_dark_have_the_same_roles():
    # The appearance swaps one theme for the other (Theme.theme).
    assert set(LIGHT["window"]) == set(DARK["window"])
    assert set(LIGHT["popover"]) == set(DARK["popover"])


def test_bars_read_straight_on_the_lightest_and_darkest_wallpaper():
    # By the wallpaper, a light edge has the light theme's bar, a dark one the
    # dark theme's.
    for role in ("textStrong", "textBody"):
        assert contrast(LIGHT["bar"][role], NAMED["grey0"]) >= 4.5, role
        assert contrast(DARK["bar"][role], NAMED["black"]) >= 4.5, role


def test_bars_read_where_the_wallpaper_changes_from_light_to_dark():
    # Where dark marks start to read better than light ones (Wallpaper's
    # tone.js), both still read as icons and large text do: 3 to 1.
    def grey(level):
        return "#" + f"{level:02x}" * 3
    light, dark = LIGHT["bar"]["textBody"], DARK["bar"]["textBody"]
    change = next(grey(v) for v in range(256) if contrast(light, grey(v)) > contrast(dark, grey(v)))
    assert contrast(light, change) >= 3 and contrast(dark, change) >= 3


@pytest.mark.parametrize("theme, behind", [("shapebit-light", "night"), ("shapebit-dark", "grey0")])
def test_bars_read_on_their_glass_over_any_wallpaper(theme, behind):
    # Following the appearance, a bar's glass is over whatever wallpaper.
    roles = THEMES[theme]["bar"]
    under = over(roles["surface"], NAMED[behind])
    for role in ("textStrong", "textBody"):
        assert contrast(over(roles[role], under), under) >= 4.5, role


def test_filled_bars_and_glass_are_in_both_themes():
    for theme in (LIGHT, DARK):
        assert {"surface", "barSolid", "barGlass", "fill", "line", "sheen", "shade"} <= set(theme["bar"])


@pytest.mark.parametrize("theme, behind", [("shapebit-light", "grey0"), ("shapebit-dark", "night")])
def test_popover_text_reads_on_its_glass(theme, behind):
    # The glass is nearly opaque; what shows through it is at most the
    # wallpaper, here the lightest or the darkest of it.
    roles = THEMES[theme]["popover"]
    for glass in ("glassTop", "glassBottom"):
        under = over(roles[glass], NAMED[behind])
        for role in ("textStrong", "textBody", "textMuted", "textFaint"):
            assert contrast(over(roles[role], under), under) >= 4.5, (glass, role)


@pytest.mark.parametrize("name", ["shapebit-light", "shapebit-dark"])
def test_shapebits_themes_are_readable_as_peoples_must_be(name):
    # theme-import refuses a theme where these do not read.
    assert resolve.unreadable(THEMES[name]) == []


@pytest.mark.parametrize("name, behind", [("shapebit-contrast-light", "grey0"), ("shapebit-contrast-dark", "night")])
def test_more_contrast_reads_at_seven_to_one(name, behind):
    # Settings > Accessibility > Increase contrast: WCAG's AAA for text, on
    # every surface it is drawn on, and lines that a person can find at 3 to 1.
    theme = THEMES[name]
    assert resolve.unreadable(theme) == []
    window = theme["window"]
    for surface in ("background", "surface", "surfaceSunken"):
        under = over(window[surface], NAMED[behind])
        for role in ("textStrong", "textBody", "textSoft", "textMuted"):
            assert contrast(over(window[role], under), under) >= 7, (surface, role)
        assert contrast(over(window["lineStrong"], under), under) >= 3, surface
    popover = theme["popover"]
    for glass in ("glassTop", "glassBottom"):
        under = over(popover[glass], NAMED[behind])
        for role in ("textStrong", "textBody", "textMuted", "textFaint"):
            assert contrast(over(popover[role], under), under) >= 7, (glass, role)


def test_window_text_reads_on_dark_surfaces():
    roles = DARK["window"]
    under = over(roles["surface"], NAMED["night"])
    for role in ("textStrong", "textBody", "textSoft", "textMuted"):
        assert contrast(over(roles[role], under), under) >= 4.5, role


def test_night_glass_is_over_the_splash_color():
    # The login screen, the lock screen, and the installer draw on night.
    assert NIGHT["window"]["background"] == NAMED["night"]
    assert contrast(NIGHT["window"]["textStrong"], over(NIGHT["window"]["surface"], NAMED["night"])) >= 4.5


# The accents

def test_default_accent_is_the_brand_violet():
    assert ACCENTS["default"] == "Violet"
    assert resolve.oklch(*ACCENTS["presets"]["Violet"]) == NAMED["violet"] == "#5b2fd6"


def test_shell_defaults_to_the_default_accent():
    assert json.loads(read("packages/shell/defaults.json"))["accent"] == ACCENTS["default"]


def test_portal_computes_colors_as_the_resolver_does():
    # The portal reads the accents from palette.json at run time, and
    # computes the accent from OKLCH in a copy of the same function.
    tree = ast.parse(read("packages/portal/backend/portal"))
    function = next(node for node in tree.body if isinstance(node, ast.FunctionDef) and node.name == "oklch")
    scope = {"math": math}
    exec(compile(ast.Module([function], []), "portal", "exec"), scope)
    for values in [*ACCENTS["presets"].values(), [*ACCENTS["custom"], 25]]:
        rgb = scope["oklch"](*values)
        assert "#" + "".join(f"{round(255 * x):02x}" for x in rgb) == resolve.oklch(*values)


@pytest.mark.parametrize("name", PRESETS)
def test_light_text_reads_on_each_accent(name):
    assert contrast(resolve.oklch(*ACCENTS["presets"][name]), NAMED["grey0"]) >= 4.5


@pytest.mark.parametrize("name", PRESETS)
def test_accent_text_reads_on_night(name):
    assert contrast(accent_ink(*ACCENTS["presets"][name]), NAMED["night"]) >= 4.5


@pytest.mark.parametrize("hue", range(0, 360, 15))
def test_accent_text_reads_on_night_for_every_custom_hue(hue):
    assert contrast(accent_ink(*ACCENTS["custom"], hue), NAMED["night"]) >= 4.5


@pytest.mark.parametrize("name", PRESETS)
def test_text_reads_on_the_deep_accent_tint(name):
    hue = ACCENTS["presets"][name][2]
    tint = resolve.oklch(*ACCENTS["softDark"], hue)
    assert contrast(NAMED["lavender50"], tint) >= 4.5


# Copies of the palette, where nothing can read it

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


# The parts that use the colors

def themed():
    """Every QML file that takes its colors from Themes, by way of its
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
    assert not found, "Take colors from Theme, which takes them from Themes:\n" + "\n".join(found)


# What Themes offers: themes by id, the accents, the signals, and the pens;
# no color of the palette by name.
API = {"named", "accent", "accentSoft", "accentInk", "accents", "defaultAccent", "signals", "pens", "oklch"}


def test_parts_use_only_what_themes_offers():
    packages = HERE.parent
    found = [f"{path.relative_to(packages)}: Themes.{name}"
             for path in packages.rglob("*.qml") if not path.is_relative_to(HERE)
             for name in re.findall(r"\bThemes\.(\w+)", path.read_text()) if name not in API]
    assert not found, "Themes offers no such name; take roles from a theme:\n" + "\n".join(found)


@pytest.mark.integration
def test_the_qml_module_reads_the_themes(tmp_path):
    runner = shutil.which("qmltestrunner-qt6") or shutil.which("qmltestrunner")
    if not runner:
        pytest.skip("qmltestrunner is missing: run in the development image")
    (tmp_path / "tst_themes.qml").write_text("""
import QtQuick
import QtTest
import Themes

TestCase {
    name: "Themes"
    function test_a_theme_has_its_roles() {
        const light = Themes.named("shapebit-light");
        compare(light.kind, "light");
        compare(String(light.window.surface), "%s");
        compare(String(Themes.named("shapebit-dark").bar.textBody), "%s");
        compare(String(Themes.named("shapebit-night").window.background), "%s");
    }
    function test_a_theme_that_is_not_there_is_the_fallback_else_shapebit_light() {
        compare(Themes.named("nowhere", "").id, "shapebit-light");
        compare(Themes.named("nowhere", "shapebit-dark").id, "shapebit-dark");
        compare(Themes.named("../builtin/shapebit-dark", "").id, "shapebit-light");
    }
    function test_the_persons_own_theme_is_read_and_read_again() {
        compare(Themes.named("sand", "").title, "Sand");
        compare(String(Themes.named("sand", "").window.background), "#f3ead8");
        Themes.reload();
        compare(Themes.named("sand", "").kind, "light");
    }
    function test_the_accent_and_the_signals() {
        compare(String(Themes.accent(Themes.defaultAccent, 0)), "%s");
        compare(String(Themes.signals.record), "%s");
        compare(Themes.pens.length, %d);
    }
}
""" % (LIGHT["window"]["surface"], DARK["bar"]["textBody"], NAMED["night"], NAMED["violet"],
       resolve.palette(PALETTE)["signals"]["record"], len(PALETTE["pens"])))
    mine = tmp_path / "data/desktop/themes"
    mine.mkdir(parents=True)
    (mine / "sand.json").write_text(json.dumps({**LIGHT, "id": "sand", "title": "Sand",
                                                "window": {**LIGHT["window"], "background": "#f3ead8"}}))
    tests = tmp_path / "tests"
    tests.mkdir()
    (tmp_path / "tst_themes.qml").rename(tests / "tst_themes.qml")
    result = subprocess.run([runner, "-platform", "offscreen", "-import", str(HERE), "-input", str(tests)],
                            env={**os.environ, "QML_XHR_ALLOW_FILE_READ": "1", "XDG_DATA_HOME": str(tmp_path / "data")},
                            capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr


def test_shapebits_own_titles_are_in_the_catalogs():
    # Their files hold them in English; the shell translates them (ThemeSettings.titleOf).
    table = set(re.findall(r'QT_TRANSLATE_NOOP\("themes", "([^"]+)"\)', (HERE / "shell/ThemeSettings.qml").read_text()))
    titles = {json.loads(path.read_text())["title"] for path in (HERE / "builtin").glob("*.json")}
    assert titles == table
