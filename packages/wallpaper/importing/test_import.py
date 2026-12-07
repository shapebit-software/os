"""wallpaper-import: the person's own pictures and adaptive wallpapers, added
to their folder with previews and measured, listed in mine.json, and
removed; what is not one, too large, or unsafe, refused, saying why."""

import importlib.machinery
import importlib.util
import json
import pathlib
import zipfile

import pytest

PIL = pytest.importorskip("PIL.Image")
pytest.importorskip("jsonschema")

from testkit import package_dir  # noqa: E402

HERE = package_dir(__file__)
loader = importlib.machinery.SourceFileLoader("wallpaper_import", str(HERE / "importing/wallpaper-import"))
spec = importlib.util.spec_from_loader("wallpaper_import", loader)
importer = importlib.util.module_from_spec(spec)
loader.exec_module(importer)


def picture(path, color=(255, 255, 255), size=(480, 270)):
    path.parent.mkdir(parents=True, exist_ok=True)
    PIL.new("RGB", size, color).save(path)


def package(folder):
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "wallpaper.json").write_text(json.dumps(
        {"version": 1, "title": "Meadow", "license": "CC0-1.0", "states": {"pattern": "{time}.png"}}))
    picture(folder / "day.png")
    picture(folder / "night.png", (0, 0, 0))
    (folder / "README.md").write_text("notes")
    return folder


def mine(folder):
    return json.loads((folder / "mine.json").read_text())


def test_a_picture_is_added_with_a_preview_and_measured(tmp_path):
    folder = tmp_path / "mjs"
    folder.mkdir()
    picture(tmp_path / "My Beach.PNG")
    assert importer.add(folder, tmp_path / "My Beach.PNG") == "my-beach"
    entry = mine(folder)["pictures"]["my-beach"]
    assert entry["title"] == "My Beach"
    assert entry["file"] == str(folder / "pictures/my-beach.png")
    assert (folder / "previews/pictures/my-beach.jpg").is_file()
    assert entry["edges"]["Top"] == pytest.approx(1, abs=0.01)
    # The same again is one more, by another name.
    assert importer.add(folder, tmp_path / "My Beach.PNG") == "my-beach-2"


def test_a_folder_and_a_zip_are_adaptive_wallpapers(tmp_path):
    folder = tmp_path / "mjs"
    folder.mkdir()
    source = package(tmp_path / "Meadow")
    assert importer.add(folder, source) == "meadow"
    with zipfile.ZipFile(tmp_path / "meadow-pack.zip", "w") as archive:
        for path in source.iterdir():
            archive.write(path, f"meadow/{path.name}")
    assert importer.add(folder, tmp_path / "meadow-pack.zip") == "meadow-2"
    # Picked by its manifest, as a file chooser picks.
    assert importer.add(folder, source / "wallpaper.json") == "meadow-3"
    meadow = mine(folder)["adaptive"]["meadow"]
    assert meadow["title"] == "Meadow" and meadow["license"] == "CC0-1.0"
    assert [(s["id"], s["when"], s["file"]) for s in meadow["states"]] == [
        ("day", {"time": "day"}, str(folder / "packages/meadow/day.png")),
        ("night", {"time": "night"}, str(folder / "packages/meadow/night.png")),
    ]
    assert (folder / "previews/packages/meadow/night.jpg").is_file()
    assert meadow["states"][1]["edges"]["Top"] == pytest.approx(0, abs=0.01)


def test_a_clip_comes_with_its_wallpaper(tmp_path):
    folder = tmp_path / "mjs"
    folder.mkdir()
    source = package(tmp_path / "meadow")
    manifest = json.loads((source / "wallpaper.json").read_text())
    manifest["transitions"] = {"between": [{"from": {"time": "day"}, "to": {"time": "night"}, "video": "sunset.webm"}]}
    (source / "wallpaper.json").write_text(json.dumps(manifest))
    (source / "sunset.webm").write_bytes(b"\x1a\x45\xdf\xa3" + bytes(16))
    importer.add(folder, source)
    between = mine(folder)["adaptive"]["meadow"]["transitions"]["between"]
    assert between[0]["video"] == str(folder / "packages/meadow/sunset.webm")
    assert (folder / "packages/meadow/sunset.webm").is_file()


def test_an_animation_gets_a_poster_of_its_first_frame(tmp_path):
    folder = tmp_path / "mjs"
    folder.mkdir()
    (tmp_path / "sea").mkdir()
    (tmp_path / "sea/wallpaper.json").write_text(json.dumps(
        {"version": 1, "title": "Sea", "states": [{"id": "waves", "animation": "waves.webp"}]}))
    frames = [PIL.new("RGB", (160, 90), (0, 0, 40 * i)) for i in range(3)]
    frames[0].save(tmp_path / "sea/waves.webp", save_all=True, append_images=frames[1:], duration=100, loop=0)
    importer.add(folder, tmp_path / "sea")
    state = mine(folder)["adaptive"]["sea"]["states"][0]
    assert state["file"] == str(folder / "previews/packages/sea/waves-poster.png")
    assert state["motion"] == {"kind": "animation", "file": str(folder / "packages/sea/waves.webp")}
    assert pathlib.Path(state["file"]).is_file()


def test_one_is_removed_with_its_files(tmp_path):
    folder = tmp_path / "mjs"
    folder.mkdir()
    picture(tmp_path / "beach.jpg")
    importer.add(folder, tmp_path / "beach.jpg")
    importer.add(folder, package(tmp_path / "meadow"))
    importer.remove(folder, "beach")
    importer.remove(folder, "meadow")
    assert mine(folder)["pictures"] == {} and mine(folder)["adaptive"] == {}
    assert not (folder / "pictures/beach.jpg").exists()
    assert not (folder / "packages/meadow").exists() and not (folder / "previews/packages/meadow").exists()


def written(path, text):
    path.write_text(text)
    return path


def unsafe_zip(path):
    with zipfile.ZipFile(path, "w") as archive:
        archive.writestr("../escape/wallpaper.json", "{}")


@pytest.mark.parametrize("make, message", [
    (lambda tmp: written(tmp / "notes.txt", "x"), "notes.txt: a picture"),
    (lambda tmp: written(tmp / "fake.png", "not a picture"), "is not a picture that can be shown"),
    (lambda tmp: (tmp / "empty").mkdir() or tmp / "empty", "has no wallpaper.json"),
    (lambda tmp: unsafe_zip(tmp / "bad.zip") or tmp / "bad.zip", "outside its folder"),
    (lambda tmp: tmp / "nowhere.png", "there is no"),
])
def test_what_is_not_a_wallpaper_is_refused(tmp_path, make, message):
    folder = tmp_path / "mjs"
    folder.mkdir()
    with pytest.raises(importer.Refused, match=message):
        importer.add(folder, make(tmp_path))
    assert not (folder / "mine.json").exists()


def test_a_picture_too_large_is_refused(tmp_path, monkeypatch):
    folder = tmp_path / "mjs"
    folder.mkdir()
    picture(tmp_path / "huge.png")
    monkeypatch.setattr(importer, "PICTURE_LIMIT", 10)
    with pytest.raises(importer.Refused, match="larger than 50 MB"):
        importer.add(folder, tmp_path / "huge.png")
