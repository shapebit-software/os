#!/usr/bin/env python3
"""Resolve the palette (palette.toml) and themes (builtin/*.toml, and later the
person's own) into the JSON that the QML module Themes and the portal read:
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

# This package's folder, wherever it is.
FEATURE = pathlib.Path(__file__).resolve().parent.parent
PALETTE = FEATURE / "palette.toml"
BUILTIN = FEATURE / "builtin"
SCHEMA = FEATURE / "format" / "theme-1.schema.json"
# The parts of a theme, each a set of roles (Themes/Roles.qml).
SECTIONS = ("window", "popover", "overDark", "overLight")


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
            print(f"{path.relative_to(FEATURE.parent)} is out of date: run `make themes`", file=sys.stderr)
        return 1 if stale else 0
    if args:
        print(__doc__, file=sys.stderr)
        return 2
    for path, value in found.items():
        path.write_text(value)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
