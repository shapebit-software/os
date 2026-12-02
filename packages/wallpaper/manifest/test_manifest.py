"""manifest.py: a wallpaper checked, and a mistake raised saying what; its
pictures measured as tone.js measures them."""

import importlib.util
import json

import pytest

PIL = pytest.importorskip("PIL.Image")
pytest.importorskip("jsonschema")

from testkit import package_dir  # noqa: E402

HERE = package_dir(__file__)
spec = importlib.util.spec_from_file_location("manifest", HERE / "manifest/manifest.py")
manifest = importlib.util.module_from_spec(spec)
spec.loader.exec_module(manifest)


def picture(path, color=(255, 255, 255), size=(480, 270)):
    path.parent.mkdir(parents=True, exist_ok=True)
    PIL.new("RGB", size, color).save(path)


def wallpaper(folder, **fields):
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "wallpaper.json").write_text(json.dumps({"version": 1, "title": folder.name.title(), **fields}))


def test_luminance_runs_from_black_to_white():
    assert manifest.luminance(0, 0, 0) == 0
    assert manifest.luminance(255, 255, 255) == pytest.approx(1)


def test_a_light_sky_over_dark_ground(tmp_path):
    sky = PIL.new("RGB", (480, 270), (20, 20, 20))
    sky.paste((240, 240, 240), (0, 0, 480, 135))
    sky.save(tmp_path / "sky.png")
    found = manifest.edges(tmp_path / "sky.png")
    assert found["Top"] > 0.8 and found["Bottom"] < 0.01
    assert found["Left"] == pytest.approx((found["Top"] + found["Bottom"]) / 2, abs=0.01)


def test_a_preview_is_small(tmp_path):
    picture(tmp_path / "big.png", size=(3840, 2160))
    manifest.preview(tmp_path / "big.png", tmp_path / "previews/big.jpg")
    with PIL.open(tmp_path / "previews/big.jpg") as preview:
        assert preview.size == (640, 360)


def test_a_title_is_a_names_words():
    assert manifest.title("dry-season-africa") == "Dry Season Africa"


def test_a_pattern_names_its_states(tmp_path):
    wallpaper(tmp_path / "meadow", states={"pattern": "meadow-{time}.png", "complete": True},
              transitions={"default": {"style": "crossfade", "seconds": 60}})
    picture(tmp_path / "meadow/meadow-day.png")
    picture(tmp_path / "meadow/meadow-night.png")
    found = manifest.read(tmp_path / "meadow")
    assert found["title"] == "Meadow" and found["transitions"]["default"]["seconds"] == 60
    assert found["states"] == [
        {"id": "meadow-day", "when": {"time": "day"}, "image": "meadow-day.png"},
        {"id": "meadow-night", "when": {"time": "night"}, "image": "meadow-night.png"},
    ]


def test_a_place_is_a_continent_or_an_area(tmp_path):
    wallpaper(tmp_path / "seasons", states={"pattern": "{place}-{season}.png"})
    picture(tmp_path / "seasons/north-america-winter.png")
    picture(tmp_path / "seasons/north-winter.png")
    states = manifest.read(tmp_path / "seasons")["states"]
    assert {s["id"]: s["when"] for s in states} == {
        "north-america-winter": {"continent": "north-america", "season": "winter"},
        "north-winter": {"area": "north", "season": "winter"},
    }


def test_a_list_of_states_with_the_sun_and_the_clock(tmp_path):
    wallpaper(tmp_path / "meadow", states=[
        {"image": "morning.png", "when": {"sun": 10}},
        {"id": "late", "image": "night.png", "when": {"clock": ["22:00", "02:00"]}},
    ])
    picture(tmp_path / "meadow/morning.png")
    picture(tmp_path / "meadow/night.png")
    states = manifest.read(tmp_path / "meadow")["states"]
    assert [(s["id"], s["when"]) for s in states] == [("morning", {"sun": 10}), ("late", {"clock": ["22:00", "02:00"]})]


def test_notes_beside_the_pictures_are_left_out(tmp_path):
    wallpaper(tmp_path / "meadow", states=[{"image": "day.png"}])
    picture(tmp_path / "meadow/day.png")
    for note in ("README.md", "LICENSE", "COPYING.txt"):
        (tmp_path / "meadow" / note).write_text("notes")
    assert [s["id"] for s in manifest.read(tmp_path / "meadow")["states"]] == ["day"]


def clip(path):
    path.write_bytes(b"\x1a\x45\xdf\xa3" + bytes(16))


def test_a_transitions_clip_is_one_of_its_files(tmp_path):
    wallpaper(tmp_path / "meadow", states={"pattern": "{time}.png"}, transitions={
        "default": {"style": "dissolve", "seconds": 30},
        "between": [{"from": {"time": "day"}, "to": {"time": "night"}, "video": "sunset.webm"}],
    })
    picture(tmp_path / "meadow/day.png")
    picture(tmp_path / "meadow/night.png")
    clip(tmp_path / "meadow/sunset.webm")
    found = manifest.read(tmp_path / "meadow")
    assert found["transitions"]["between"][0]["video"] == "sunset.webm"
    assert [s["id"] for s in found["states"]] == ["day", "night"]


def test_layers_are_apart_from_the_states(tmp_path):
    wallpaper(tmp_path / "meadow", states={"pattern": "{time}.png"}, layers=[
        {"image": "sun.png", "when": {"time": "day"}, "move": {"by": "sun", "path": [[0.1, 0.8], [0.9, 0.8]]}, "size": 0.1},
        {"image": "stars.png", "fade": {"sun": [-2, -12]}},
    ])
    for name in ("day.png", "night.png", "sun.png", "stars.png"):
        picture(tmp_path / "meadow" / name)
    found = manifest.read(tmp_path / "meadow")
    assert [s["id"] for s in found["states"]] == ["day", "night"]
    assert [layer["image"] for layer in found["layers"]] == ["sun.png", "stars.png"]


@pytest.mark.parametrize("make, message", [
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}], layers=[{"image": "sun.png"}]),
                   picture(root / "meadow/day.png")), "meadow: no sun.png"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}], layers=[{"image": "sun.jpg"}]),
                   picture(root / "meadow/day.png")), "meadow/wallpaper.json"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}]), picture(root / "meadow/day.png"),
                   clip(root / "meadow/extra.webm")), "meadow/extra.webm is in no transition"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}], transitions={"between": [
                       {"from": {}, "to": {}, "video": "sunset.webm"}]}), picture(root / "meadow/day.png")),
     "meadow: no sunset.webm"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}], transitions={"between": [
                       {"from": {}, "to": {}, "video": "sunset.webm"}]}), picture(root / "meadow/day.png"),
                   (root / "meadow/sunset.webm").write_text("not a clip")), "sunset.webm is not a WebM clip"),
    (lambda root: picture(root / "meadow/day.png"), "meadow/ has no wallpaper.json"),
    (lambda root: (wallpaper(root / "meadow", states={"pattern": "{time}.png", "complete": True}),
                   picture(root / "meadow/day.png")), "meadow: missing night.png"),
    (lambda root: (wallpaper(root / "meadow", states={"pattern": "{time}.png"}),
                   picture(root / "meadow/dusk.png")), "dusk.png is not named as its pattern"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}]),
                   picture(root / "meadow/day.png"), picture(root / "meadow/night.png")), "meadow/night.png is in no state"),
    (lambda root: wallpaper(root / "meadow", states=[{"image": "day.png"}]), "meadow: no day.png"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png"}]), picture(root / "meadow/day.png"),
                   (root / "meadow/notes.txt").write_text("x")), "meadow/notes.txt: a picture"),
    (lambda root: (wallpaper(root / "meadow", states=[{"image": "day.png", "when": {"weather": "rain"}}]),
                   picture(root / "meadow/day.png")), "meadow/wallpaper.json"),
])
def test_a_mistake_says_what(tmp_path, make, message):
    make(tmp_path)
    with pytest.raises(manifest.Mistake, match=message.replace(".", r"\.")):
        manifest.read(tmp_path / "meadow")
