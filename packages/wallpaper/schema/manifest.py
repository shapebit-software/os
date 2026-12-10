"""Wallpapers as the package's build and the person's importing both read
them (pictures/build.py, importing/wallpaper-import): a picture, PNG or
JPEG, is one wallpaper; a folder with a wallpaper.json is an adaptive one,
whose manifest the schema beside this module describes
(wallpaper-1.schema.json). Each is checked, and a mistake raised, saying
what is wrong; and each picture measured: how light it is along its edges,
for the text and icons on it, as the QML module's tone.js decides."""

import itertools
import json
import pathlib
import re

HERE = pathlib.Path(__file__).resolve().parent
SCHEMA = json.loads((HERE / "wallpaper-1.schema.json").read_text())

# The pictures: PNGs, or JPEGs; animations: WebP, whose files begin with
# RIFF's mark and say WEBP; and videos and clips: WebM, whose files begin
# with EBML's mark.
KINDS = {".png", ".jpg", ".jpeg"}
ANIMATIONS = {".webp"}
CLIPS = {".webm"}
EBML = b"\x1a\x45\xdf\xa3"
NAME = re.compile(r"[a-z0-9]+(-[a-z0-9]+)*")
# What a wallpaper may have beside its pictures, and is left out.
NOTES = re.compile(r"(README|LICENSE|COPYING)(\..+)?", re.I)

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

# How deep the band along an edge is, as a share of the picture; small, as
# the bands' means need few pixels.
BAND = 0.15
SIZE = (48, 27)
# A preview: small, for Settings' tiles.
PREVIEW = (640, 360)


class Mistake(Exception):
    pass


def title(stem):
    """A name's words, as its title: "dry-season" is "Dry Season"."""
    return " ".join(word.capitalize() for word in re.split(r"[-_ ]+", stem) if word)


def luminance(r, g, b):
    """Relative luminance (WCAG) of sRGB channels from 0 to 255."""
    def linear(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)


def edges(path):
    """How light a picture is along each edge: { "Top", "Bottom", "Left",
    "Right" }, each the mean luminance of a band 15% deep."""
    from PIL import Image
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


def preview(path, target):
    """A small JPEG of a picture at target, for Settings' tiles."""
    from PIL import Image
    target.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(path) as picture:
        small = picture.convert("RGB")
        small.thumbnail(PREVIEW, Image.Resampling.LANCZOS)
        small.save(target, "JPEG", quality=85, optimize=True)


def expand(pattern, files):
    """The states of a pattern, such as "{place}-{season}-{time}.png", of the
    files there are: { file: when }, and its placeholders; a file the
    pattern does not name is a mistake."""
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
            if key == "place":
                key = "continent" if word in WORDS["continent"] else "area"
            when[key] = word
        found[name] = when
    return found, keys


def missing(pattern, keys, files):
    """Each combination of a pattern's words, but optional ones, that no file has."""
    lists = [[w for w in WORDS[key] if w not in OPTIONAL] for key in keys]
    absent = []
    for combination in itertools.product(*lists):
        name = pattern
        for key, word in zip(keys, combination):
            name = name.replace("{" + key + "}", word, 1)
        if name not in files:
            absent.append(name)
    return absent


def still(folder, state, target):
    """A state's still, a picture at target: its image or its poster; or, for
    an animation, its first frame; for a video, its first frame by FFmpeg,
    where there is one, else a mistake. None for a picture, which is its
    own still."""
    import shutil
    import subprocess
    if "image" in state:
        return None
    if "poster" in state:
        return folder / state["poster"]
    target.parent.mkdir(parents=True, exist_ok=True)
    if "animation" in state:
        from PIL import Image
        with Image.open(folder / state["animation"]) as animation:
            animation.seek(0)
            animation.convert("RGB").save(target)
        return target
    if not shutil.which("ffmpeg"):
        raise Mistake(f"{folder.name}/{state['video']} has no poster, which a video needs here")
    done = subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(folder / state["video"]),
                           "-frames:v", "1", str(target)], capture_output=True, text=True)
    if done.returncode or not target.is_file():
        raise Mistake(f"{folder.name}/{state['video']} has no first frame: {done.stderr.strip()}")
    return target


def media(state):
    """A state's file that shows: its image, animation, or video."""
    return state.get("image") or state.get("animation") or state.get("video")


def kind_of(folder, name):
    """A file's kind, checked by what it begins with, not by its name only."""
    suffix = pathlib.PurePath(name).suffix
    with open(folder / name, "rb") as file:
        head = file.read(12)
    if suffix in CLIPS and head[:4] != EBML:
        raise Mistake(f"{folder.name}/{name} is not a WebM clip")
    if suffix in ANIMATIONS and (head[:4] != b"RIFF" or head[8:12] != b"WEBP"):
        raise Mistake(f"{folder.name}/{name} is not a WebP picture")
    return suffix


def read(folder):
    """An adaptive wallpaper, checked: its manifest's fields, and its states,
    each { id, when, image, animation, video, poster }, as files of the
    folder; every file there is one of them, a layer, or a clip."""
    import jsonschema
    manifest_path = folder / "wallpaper.json"
    if not manifest_path.is_file():
        raise Mistake(f"{folder.name}/ has no wallpaper.json: a folder is an adaptive wallpaper")
    try:
        manifest = json.loads(manifest_path.read_text())
        jsonschema.validate(manifest, SCHEMA)
    except (json.JSONDecodeError, jsonschema.ValidationError) as error:
        raise Mistake(f"{folder.name}/wallpaper.json: {getattr(error, 'message', error)}") from None
    names = sorted(p.name for p in folder.iterdir()
                   if p.name != "wallpaper.json" and not p.name.startswith(".") and not NOTES.fullmatch(p.name))
    for name in names:
        path = pathlib.PurePath(name)
        if path.suffix not in KINDS | ANIMATIONS | CLIPS or not NAME.fullmatch(path.stem):
            raise Mistake(f"{folder.name}/{name}: a picture, an animation, or a clip, named in lowercase words "
                          "joined by hyphens, or nothing")
    layered = {layer["image"] for layer in manifest.get("layers", [])}
    clips = {rule["video"] for rule in manifest.get("transitions", {}).get("between", []) if "video" in rule}
    states = manifest["states"]
    if isinstance(states, dict):
        pictures = [n for n in names if pathlib.PurePath(n).suffix in KINDS and n not in layered]
        found, keys = expand(states["pattern"], pictures)
        if states.get("complete"):
            absent = missing(states["pattern"], keys, pictures)
            if absent:
                raise Mistake(f"{folder.name}: missing {', '.join(absent)}")
        listed = [{"image": name, "when": when} for name, when in found.items()]
    else:
        listed = states
    used = layered | clips | {media(s) for s in listed} | {s["poster"] for s in listed if "poster" in s}
    for name in sorted(set(names) - used):
        raise Mistake(f"{folder.name}/{name} is in no state, layer, or transition")
    for name in sorted(used - set(names)):
        raise Mistake(f"{folder.name}: no {name}")
    for name in sorted(used):
        kind_of(folder, name)
    resolved, ids = [], set()
    for state in listed:
        state_id = state.get("id", pathlib.PurePath(media(state)).stem)
        if state_id in ids:
            raise Mistake(f"{folder.name}: two states are {state_id}")
        ids.add(state_id)
        resolved.append({"id": state_id, "when": state.get("when", {}),
                         **{key: state[key] for key in ("image", "animation", "video", "poster") if key in state}})
    found = {"title": manifest["title"], "authors": manifest.get("authors", []), "states": resolved}
    for key in ("license", "transitions", "focus", "layers"):
        if key in manifest:
            found[key] = manifest[key]
    return found
