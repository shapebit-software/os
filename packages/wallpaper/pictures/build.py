#!/usr/bin/python3
"""The wallpapers as the system has them, from the originals in SOURCE (the
repository wallpapers), each checked (manifest/manifest.py): each picture
installed in FOLDER as a JPEG of high quality, far smaller than the PNG it is
made from, at the same place, with a small preview of it in FOLDER/previews;
each clip of a transition as it is; and FOLDER/backgrounds.json, the index
the shell and the login screen read:
every wallpaper, its states, and how light each picture is along its edges.
The package's build runs it; a mistake stops it, saying what is wrong.

Usage: build.py SOURCE FOLDER"""

import json
import pathlib
import shutil
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1] / "manifest"))
import manifest  # noqa: E402

# High quality, with color at full resolution (4:4:4), so that flat colors
# keep clean edges.
JPEG = {"quality": 92, "subsampling": 0, "optimize": True, "progressive": True}
# The repository's own files beside the wallpapers.
METADATA = {"README.md", "LICENSE", ".git", ".gitignore", ".gitattributes"}


def install(path, target, out):
    """A picture as a JPEG at target in out, with its preview, and its edges;
    without out, only where it would be."""
    if not out:
        return {"file": target}
    from PIL import Image
    jpeg = out / target
    jpeg.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(path) as picture:
        picture.convert("RGB").save(jpeg, "JPEG", **JPEG)
    manifest.preview(jpeg, out / "previews" / target)
    return {"file": target, "preview": "previews/" + target, "edges": manifest.edges(jpeg)}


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
            if not manifest.NAME.fullmatch(path.name):
                raise manifest.Mistake(f"{path.name}/: a folder is named in lowercase words joined by hyphens")
            wallpaper = manifest.read(path)
            for state in wallpaper["states"]:
                motion = {kind: state.pop(kind) for kind in ("animation", "video") if kind in state}
                with tempfile.TemporaryDirectory() as scratch:
                    picture = (manifest.still(path, {**state, **motion}, pathlib.Path(scratch) / "poster.png") if motion and out
                               else path / state.get("image", state.get("poster", "")))
                    state.pop("poster", None)
                    image = state.pop("image", None) or state["id"] + ".png"
                    state.update(install(picture, f"{path.name}/{pathlib.PurePath(image).stem}.jpg", out))
                # Its motion, as it is, over its still.
                for kind, name in motion.items():
                    if out:
                        shutil.copyfile(path / name, out / path.name / name)
                    state["motion"] = {"kind": kind, "file": f"{path.name}/{name}"}
            # Its layers' pictures and its clips, as they are.
            for layer in wallpaper.get("layers", []):
                if out:
                    (out / path.name).mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(path / layer["image"], out / path.name / layer["image"])
                layer["image"] = f"{path.name}/{layer['image']}"
            for rule in wallpaper.get("transitions", {}).get("between", []):
                if "video" in rule:
                    if out:
                        (out / path.name).mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(path / rule["video"], out / path.name / rule["video"])
                    rule["video"] = f"{path.name}/{rule['video']}"
            index["adaptive"][path.name] = wallpaper
        elif path.suffix in manifest.KINDS and manifest.NAME.fullmatch(path.stem):
            index["pictures"][path.stem] = {"title": manifest.title(path.stem),
                                            **install(path, f"{path.stem}.jpg", out)}
        else:
            raise manifest.Mistake(f"{path.name}: a picture (PNG or JPEG) named in lowercase words joined by "
                                   "hyphens, or a folder with a wallpaper.json")
    if not index["pictures"] and not index["adaptive"]:
        raise manifest.Mistake(f"no wallpapers in {source}: git submodule update --init")
    if out:
        (out / "backgrounds.json").write_text(json.dumps(index, indent=2, sort_keys=True) + "\n")
    return index


def check(source):
    """Every wallpaper in source, checked, as the index would have it, but
    without pictures: a mistake raises manifest.Mistake."""
    return write(source)


def main(args):
    if len(args) != 2:
        sys.exit(__doc__)
    try:
        write(*args)
    except manifest.Mistake as mistake:
        sys.exit(f"error: {mistake}")


if __name__ == "__main__":
    main(sys.argv[1:])
