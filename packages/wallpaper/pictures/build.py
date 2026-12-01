#!/usr/bin/python3
"""The pictures as the system has them, from the originals in SOURCE: each a
JPEG of high quality in FOLDER, far smaller than the PNG it is made from, at
the same place: NAME.jpg for a picture, SET/NAME.jpg for one of an adaptive
wallpaper's, a folder of them (Wallpaper/adaptive.js); and
FOLDER/backgrounds.json, every picture there is, by that name, with how light
it is along its edges: { "Top", "Bottom", "Left", "Right" }, each the mean
relative luminance (WCAG) of a band 15% deep along that edge, as the QML
module's tone.js measures a picture of the person's own, so that the shell
knows at once which marks read on each. The package's build runs it.

Usage: build.py SOURCE FOLDER"""

import json
import pathlib
import sys

from PIL import Image

BAND = 0.15
# Small: the bands' means need few pixels, as tone.js draws them.
SIZE = (48, 27)
# High quality, with color at full resolution (4:4:4), so that flat colors
# keep clean edges.
JPEG = {"quality": 92, "subsampling": 0, "optimize": True, "progressive": True}


def luminance(r, g, b):
    def linear(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)


def edges(path):
    with Image.open(path) as picture:
        small = picture.convert("RGB").resize(SIZE, Image.Resampling.BOX)
    width, height = small.size
    rows, columns = max(1, round(height * BAND)), max(1, round(width * BAND))
    pixels = small.load()
    level = [[luminance(*pixels[x, y]) for x in range(width)] for y in range(height)]
    mean = lambda values: round(sum(values) / len(values), 4)
    return {
        "Top": mean([v for row in level[:rows] for v in row]),
        "Bottom": mean([v for row in level[-rows:] for v in row]),
        "Left": mean([v for row in level for v in row[:columns]]),
        "Right": mean([v for row in level for v in row[-columns:]]),
    }


# The originals: PNGs, or JPEGs as they are.
KINDS = {".png", ".jpg", ".jpeg"}


def originals(source):
    """The pictures in source, and in its folders, one deep, by the name the
    system has them under."""
    source = pathlib.Path(source)
    found = {}
    for path in sorted([*source.glob("*"), *source.glob("*/*")]):
        if path.is_file() and path.suffix.lower() in KINDS:
            found[path.relative_to(source).with_suffix(".jpg").as_posix()] = path
    return found


def write(source, folder):
    """Each picture as a JPEG in folder, and how light each is. Without any,
    such as in a clone without its submodule, the build fails rather than
    the system having no wallpapers."""
    folder = pathlib.Path(folder)
    found = originals(source)
    if not found:
        sys.exit(f"error: no pictures in {source}: git submodule update --init")
    measured = {}
    for name, path in found.items():
        target = folder / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with Image.open(path) as picture:
            picture.convert("RGB").save(target, "JPEG", **JPEG)
        measured[name] = edges(target)
    (folder / "backgrounds.json").write_text(json.dumps(measured, indent=2, sort_keys=True) + "\n")


def main(args):
    if len(args) != 2:
        sys.exit(__doc__)
    write(*args)


if __name__ == "__main__":
    main(sys.argv[1:])
