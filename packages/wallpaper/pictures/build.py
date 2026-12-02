#!/usr/bin/python3
"""The wallpapers as the system has them, from the originals in SOURCE (the
repository wallpapers): a picture, NAME.png or NAME.jpg, is one wallpaper;
a folder with a wallpaper.json is an adaptive one, whose manifest the schema
beside this program describes (wallpaper-1.schema.json). Each is checked,
each picture installed in FOLDER as a JPEG of high quality, far smaller than
the PNG it is made from, at the same place, with a small preview of it in
FOLDER/previews; and FOLDER/backgrounds.json, the index the shell and the
login screen read: every wallpaper, and each picture's edges: { "Top",
"Bottom", "Left", "Right" }, each the mean relative luminance (WCAG) of a band
15% deep along that edge, as the QML module's tone.js measures a picture of
the person's own, so that the shell knows at once which marks read on each.
The package's build runs it; a mistake stops it, saying what is wrong.

Usage: build.py SOURCE FOLDER"""

import itertools
import json
import pathlib
import re
import sys

import jsonschema
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
SCHEMA = json.loads((HERE / "wallpaper-1.schema.json").read_text())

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


# The pictures: PNGs, or JPEGs as they are.
KINDS = {".png", ".jpg", ".jpeg"}
# The repository's own files beside the wallpapers.
METADATA = {"README.md", "LICENSE", ".git", ".gitignore", ".gitattributes"}
NAME = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")
# A preview: small, for Settings' tiles.
PREVIEW = (640, 360)

# The words of a pattern's placeholders, as wallpaper.json's "when" has
# them; a place is a continent or an area. Antarctica is never required.
WORDS = {
    "season": ["spring", "summer", "autumn", "winter"],
    "time": ["day", "night"],
    "continent": ["africa", "antarctica", "asia", "australia", "europe", "north-america", "south-america"],
    "area": ["north", "desert", "tropics"],
}
WORDS["place"] = WORDS["continent"] + WORDS["area"]
OPTIONAL = {"antarctica"}


class Mistake(Exception):
    pass


def install(path, target, folder):
    """A picture as a JPEG at target in folder, with its preview, and its edges."""
    jpeg = folder / target
    preview = folder / "previews" / target
    for out in (jpeg, preview):
        out.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(path) as picture:
        rgb = picture.convert("RGB")
        rgb.save(jpeg, "JPEG", **JPEG)
        small = rgb.copy()
        small.thumbnail(PREVIEW, Image.Resampling.LANCZOS)
        small.save(preview, "JPEG", quality=85, optimize=True)
    return {"file": target, "preview": "previews/" + target, "edges": edges(jpeg)}


def expand(pattern, files):
    """The states of a pattern, such as "{place}-{season}-{time}.png", of the
    files there are: { file: when }; a file the pattern does not name is a
    mistake."""
    keys = re.findall(r"\{(\w+)\}", pattern)
    regex = re.escape(pattern)
    for key in keys:
        words = sorted(WORDS[key], key=len, reverse=True)
        regex = regex.replace(re.escape("{" + key + "}"), "(" + "|".join(map(re.escape, words)) + ")", 1)
    found = {}
    for name in files:
        match = re.fullmatch(regex, name)
        if not match:
            raise Mistake(f"{name} is not named as its pattern {pattern} says")
        when = {}
        for key, word in zip(keys, match.groups()):
            when["continent" if key == "place" and word in WORDS["continent"] else "area" if key == "place" else key] = word
        found[name] = when
    return found, keys


def complete(pattern, keys, files):
    """Each combination of the pattern's words, but optional ones, that no file has."""
    lists = [[w for w in WORDS[key] if w not in OPTIONAL] for key in keys]
    missing = []
    for combination in itertools.product(*lists):
        name = pattern
        for key, word in zip(keys, combination):
            name = name.replace("{" + key + "}", word, 1)
        if name not in files:
            missing.append(name)
    return missing


def adaptive(folder, out=None):
    """An adaptive wallpaper: its manifest, checked, and its states, installed
    in out; without out, only checked."""
    manifest_path = folder / "wallpaper.json"
    if not manifest_path.is_file():
        raise Mistake(f"{folder.name}/ has no wallpaper.json: a folder is an adaptive wallpaper")
    try:
        manifest = json.loads(manifest_path.read_text())
        jsonschema.validate(manifest, SCHEMA)
    except (json.JSONDecodeError, jsonschema.ValidationError) as error:
        raise Mistake(f"{folder.name}/wallpaper.json: {getattr(error, 'message', error)}") from None
    files = sorted(p.name for p in folder.iterdir() if p.name != "wallpaper.json")
    for name in files:
        if pathlib.PurePath(name).suffix not in KINDS or not NAME.fullmatch(pathlib.PurePath(name).stem):
            raise Mistake(f"{folder.name}/{name}: a picture, named in lowercase words joined by hyphens, or nothing")
    states = manifest["states"]
    if isinstance(states, dict):
        found, keys = expand(states["pattern"], files)
        if states.get("complete"):
            missing = complete(states["pattern"], keys, files)
            if missing:
                raise Mistake(f"{folder.name}: missing {', '.join(missing)}")
        listed = [{"image": name, "when": when} for name, when in found.items()]
    else:
        listed = states
        named = {state["image"] for state in listed}
        for name in sorted(set(files) - named):
            raise Mistake(f"{folder.name}/{name} is in no state")
        for name in sorted(named - set(files)):
            raise Mistake(f"{folder.name}: no {name}")
    resolved, ids = [], set()
    for state in listed:
        image = state["image"]
        state_id = state.get("id", pathlib.PurePath(image).stem)
        if state_id in ids:
            raise Mistake(f"{folder.name}: two states are {state_id}")
        ids.add(state_id)
        target = f"{folder.name}/{pathlib.PurePath(image).stem}.jpg"
        installed = install(folder / image, target, out) if out else {"file": target}
        resolved.append({"id": state_id, "when": state.get("when", {}), **installed})
    entry = {"title": manifest["title"], "authors": manifest.get("authors", []), "states": resolved}
    for key in ("license", "transitions", "focus"):
        if key in manifest:
            entry[key] = manifest[key]
    return entry


def title(stem):
    return " ".join(word.capitalize() for word in stem.split("-"))


def write(source, folder=None):
    """Every wallpaper in source, installed in folder, and the index; without
    folder, only checked, and the index returned. Without any wallpaper,
    such as in a clone without its submodule, the build fails rather than
    the system having none."""
    source, out = pathlib.Path(source), pathlib.Path(folder) if folder else None
    index = {"version": 1, "pictures": {}, "adaptive": {}}
    for path in sorted(source.iterdir()):
        if path.name in METADATA:
            continue
        if path.is_dir():
            if not NAME.fullmatch(path.name):
                raise Mistake(f"{path.name}/: a folder is named in lowercase words joined by hyphens")
            index["adaptive"][path.name] = adaptive(path, out)
        elif path.suffix in KINDS and NAME.fullmatch(path.stem):
            target = f"{path.stem}.jpg"
            index["pictures"][path.stem] = {"title": title(path.stem), **(install(path, target, out) if out else {"file": target})}
        else:
            raise Mistake(f"{path.name}: a picture (PNG or JPEG) named in lowercase words joined by hyphens, "
                          "or a folder with a wallpaper.json")
    if not index["pictures"] and not index["adaptive"]:
        raise Mistake(f"no wallpapers in {source}: git submodule update --init")
    if out:
        (out / "backgrounds.json").write_text(json.dumps(index, indent=2, sort_keys=True) + "\n")
    return index


def check(source):
    """Every wallpaper in source, checked, as the index would have it, but
    without pictures: a mistake raises Mistake."""
    return write(source)


def main(args):
    if len(args) != 2:
        sys.exit(__doc__)
    try:
        write(*args)
    except Mistake as mistake:
        sys.exit(f"error: {mistake}")


if __name__ == "__main__":
    main(sys.argv[1:])
