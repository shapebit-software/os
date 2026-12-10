#!/usr/bin/env python3
"""Resolve the palette (palette.toml) and themes (builtin/*.toml, and later the
person's own) into the JSON that the QML module ShapeBit.Themes and the portal read:
every color as "#rrggbb", or "#aarrggbb" with an opacity, as Qt writes them,
and every role a theme leaves out taken from the theme it extends, or else
from ShapeBit's of its kind. The built-in themes' JSON and palette.json are
committed beside their TOML, so the source tree reads as the installed
system does; test_themes.py fails when one is out of date.

Usage: resolve.py           write palette.json and builtin/*.json (make themes)
       resolve.py --check   exit 1 if one is out of date
"""

import json
import math
import pathlib
import sys
import tomllib

# This package's folder in the source tree; installed, with the import
# helper (importing/theme-import), it reads the system's.
FEATURE = pathlib.Path(__file__).resolve().parent.parent
SYSTEM = pathlib.Path("/usr/share/shapebit/themes")
SOURCE = (FEATURE / "palette.toml").is_file()
PALETTE = (FEATURE if SOURCE else SYSTEM) / "palette.toml"
BUILTIN = (FEATURE if SOURCE else SYSTEM) / "builtin"
SCHEMA = FEATURE / "schema" / "theme-1.schema.json" if SOURCE else SYSTEM / "theme-1.schema.json"
# The parts of a theme, each a set of roles (qml-library/ShapeBit/Themes/Roles.qml).
SECTIONS = ("window", "popover", "bar")


class Invalid(ValueError):
    """A theme that is not one, saying why."""


def linear(l, c, h):
    """OKLCH as linear sRGB, which may fall outside 0 to 1."""
    a, b = c * math.cos(math.radians(h)), c * math.sin(math.radians(h))
    l_ = (l + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m_ = (l - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s_ = (l - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return (4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
            -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
            -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_)


def oklch(l, c, h):
    """An OKLCH color as "#rrggbb", as Themes.oklch makes it."""
    def channel(x):
        x = min(1, max(0, x))
        return round(255 * (12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055))
    return "#" + "".join(f"{channel(x):02x}" for x in linear(l, c, h))


def load(path=PALETTE):
    with open(path, "rb") as file:
        return tomllib.load(file)


def colors(table):
    """A table's colors by name, as "#rrggbb"."""
    return {name: value.lower() if isinstance(value, str) else oklch(*value["oklch"])
            for name, value in table.get("colors", {}).items()}


def color(value, named, where):
    """A role's value as "#rrggbb", or "#aarrggbb" with an opacity: hex or a
    name, or { color, alpha }."""
    name, alpha = (value, None) if isinstance(value, str) else (value["color"], value["alpha"])
    if name.startswith("#"):
        hex_ = name.lower()
    elif name in named:
        hex_ = named[name]
    else:
        raise Invalid(f"{where}: no color named {name}")
    return hex_ if alpha is None else f"#{round(alpha * 255):02x}{hex_[1:]}"


def palette(table):
    """What programs read of the palette: the accents, the signals, and the pens."""
    named = colors(table)
    return {
        "accents": table["accents"],
        "signals": {role: color(value, named, f"signals.{role}") for role, value in table["signals"].items()},
        "pens": table["pens"],
    }


def check(table, where):
    """Fails unless the table is a theme as the schema says, where
    python3-jsonschema is installed: the build's and the tests' machines."""
    try:
        import jsonschema
    except ImportError:
        return
    errors = sorted(jsonschema.Draft202012Validator(json.loads(SCHEMA.read_text())).iter_errors(table), key=str)
    if errors:
        error = errors[0]
        place = ".".join(str(p) for p in error.absolute_path) or "theme"
        raise Invalid(f"{where}: {place}: {error.message}")


def theme(path, folders=(BUILTIN,), named=None, seen=()):
    """A theme's file resolved, with what it extends: id, title, kind, and
    each section's roles. folders are where the themes it extends are, by
    name."""
    path = pathlib.Path(path)
    ident = path.stem
    if ident in seen:
        raise Invalid(f"{ident}: extends itself, by way of {' and '.join(seen)}")
    try:
        table = load(path)
    except tomllib.TOMLDecodeError as error:
        raise Invalid(f"{ident}: not TOML: {error}") from None
    check(table, ident)
    named = {**(colors(load()) if named is None else named)}
    own = {**named, **colors(table)}
    parent = table.get("extends")
    if parent == ident:
        raise Invalid(f"{ident}: extends itself")
    # ShapeBit's of its kind, but for that one itself.
    if parent is None and ident != f"shapebit-{table['kind']}":
        parent = f"shapebit-{table['kind']}"
    base = {}
    if parent:
        found = next((f / f"{parent}.toml" for f in folders if (f / f"{parent}.toml").is_file()), None)
        if found is None:
            raise Invalid(f"{ident}: extends {parent}, which is no theme")
        base = theme(found, folders, named, (*seen, ident))
    resolved = {"id": ident, "title": table["title"], "kind": table["kind"]}
    for section in SECTIONS:
        roles = {role: color(value, own, f"{ident}: {section}.{role}") for role, value in table.get(section, {}).items()}
        resolved[section] = {**base.get(section, {}), **roles}
    return resolved


def contrast(one, other):
    """The WCAG contrast ratio of two "#rrggbb" colors."""
    def luminance(color):
        rgb = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
        rgb = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in rgb]
        return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]
    high, low = sorted([luminance(one), luminance(other)], reverse=True)
    return (high + 0.05) / (low + 0.05)


def over(color, behind):
    """A "#aarrggbb" or "#rrggbb" color laid over an opaque one, as "#rrggbb"."""
    if len(color) == 7:
        return color
    alpha = int(color[1:3], 16) / 255
    top, under = color[3:], behind[1:]
    return "#" + "".join(f"{round(alpha * int(top[i:i + 2], 16) + (1 - alpha) * int(under[i:i + 2], 16)):02x}"
                         for i in (0, 2, 4))


# Text must read as WCAG AA asks of body text.
READABLE = 4.5
# The lightest and the darkest of what may show through: white, and night.
LIGHTEST, DARKEST = "#ffffff", "#1f1a3c"


def unreadable(resolved):
    """Where a resolved theme's main text does not read: on its windows'
    surfaces and its popovers' glass, over the lightest or the darkest
    wallpaper, its kind's; and on its bars, straight on a wallpaper of its
    kind, the lightest or the darkest, and on their own glass over the
    other; each as "section.text on section.surface", with the ratio."""
    light = resolved["kind"] == "light"
    behind, other = (LIGHTEST, DARKEST) if light else (DARKEST, LIGHTEST)
    found = []

    def check(section, text, surface, under):
        roles = resolved[section]
        if text not in roles or (surface and surface not in roles):
            return
        ground = over(roles[surface], under) if surface else under
        ratio = contrast(over(roles[text], ground), ground)
        if ratio < READABLE:
            on = f"{section}.{surface}" if surface else ("a light wallpaper" if light else "a dark wallpaper")
            found.append(f"{section}.{text} on {on}: {ratio:.1f} to 1")

    for text in ("textStrong", "textBody"):
        for surface in ("surface", "background"):
            check("window", text, surface, behind)
        for glass in ("glassTop", "glassBottom"):
            check("popover", text, glass, behind)
        check("bar", text, None, LIGHTEST if light else "#000000")
        check("bar", text, "surface", other)
    return found


def text(value):
    return json.dumps(value, indent=2) + "\n"


def outputs():
    """Each file this writes, by path, and its text."""
    found = {FEATURE / "palette.json": text(palette(load()))}
    for path in sorted(BUILTIN.glob("*.toml")):
        found[path.with_suffix(".json")] = text(theme(path))
    return found


def main(args):
    found = outputs()
    if args == ["--check"]:
        stale = [p for p, t in found.items() if not p.is_file() or p.read_text() != t]
        for path in stale:
            print(f"{path.relative_to(FEATURE.parent)} is out of date: run sbd themes", file=sys.stderr)
        return 1 if stale else 0
    if args:
        print(__doc__, file=sys.stderr)
        return 2
    for path, value in found.items():
        path.write_text(value)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
