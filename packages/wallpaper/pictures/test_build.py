"""build.py: the wallpapers checked, their pictures installed as JPEGs with
previews and measured as tone.js measures them, and the index; a mistake
stops the build, saying what is wrong."""

import importlib.util
import json

import pytest

PIL = pytest.importorskip("PIL.Image")
pytest.importorskip("jsonschema")

from testkit import package_dir  # noqa: E402

HERE = package_dir(__file__)
spec = importlib.util.spec_from_file_location("build", HERE / "pictures/build.py")
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)


def picture(path, color=(255, 255, 255), size=(480, 270)):
    path.parent.mkdir(parents=True, exist_ok=True)
    PIL.new("RGB", size, color).save(path)


def manifest(folder, **fields):
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "wallpaper.json").write_text(json.dumps({"version": 1, "title": folder.name.title(), **fields}))


def test_luminance_runs_from_black_to_white():
    assert build.luminance(0, 0, 0) == 0
    assert build.luminance(255, 255, 255) == pytest.approx(1)


def test_a_light_sky_over_dark_ground(tmp_path):
    sky = PIL.new("RGB", (480, 270), (20, 20, 20))
    sky.paste((240, 240, 240), (0, 0, 480, 135))
    sky.save(tmp_path / "sky.png")
    found = build.edges(tmp_path / "sky.png")
    assert found["Top"] > 0.8 and found["Bottom"] < 0.01
    assert found["Left"] == pytest.approx((found["Top"] + found["Bottom"]) / 2, abs=0.01)


def test_a_picture_and_an_adaptive_wallpaper_are_installed(tmp_path):
    source, out = tmp_path / "in", tmp_path / "out"
    picture(source / "white-sky.png")
    (source / "LICENSE").parent.mkdir(exist_ok=True)
    (source / "LICENSE").write_text("license")
    manifest(source / "meadow", states={"pattern": "meadow-{time}.png", "complete": True},
             transitions={"default": {"style": "crossfade", "seconds": 60}})
    picture(source / "meadow/meadow-day.png")
    picture(source / "meadow/meadow-night.png", (0, 0, 0))
    build.main([str(source), str(out)])
    with PIL.open(out / "white-sky.jpg") as jpeg:
        assert jpeg.format == "JPEG" and jpeg.size == (480, 270)
    with PIL.open(out / "previews/white-sky.jpg") as preview:
        assert preview.size[0] <= 640
    index = json.loads((out / "backgrounds.json").read_text())
    assert index["pictures"]["white-sky"]["title"] == "White Sky"
    assert index["pictures"]["white-sky"]["file"] == "white-sky.jpg"
    assert index["pictures"]["white-sky"]["edges"]["Top"] == pytest.approx(1, abs=0.01)
    meadow = index["adaptive"]["meadow"]
    assert meadow["title"] == "Meadow" and meadow["transitions"]["default"]["seconds"] == 60
    assert [(s["id"], s["when"], s["file"]) for s in meadow["states"]] == [
        ("meadow-day", {"time": "day"}, "meadow/meadow-day.jpg"),
        ("meadow-night", {"time": "night"}, "meadow/meadow-night.jpg"),
    ]
    assert (out / "previews/meadow/meadow-night.jpg").is_file()
    assert meadow["states"][1]["edges"]["Top"] == pytest.approx(0, abs=0.01)


def test_a_place_is_a_continent_or_an_area(tmp_path):
    manifest(tmp_path / "seasons", states={"pattern": "{place}-{season}.png"})
    picture(tmp_path / "seasons/north-america-winter.png")
    picture(tmp_path / "seasons/north-winter.png")
    states = build.check(tmp_path)["adaptive"]["seasons"]["states"]
    assert {s["id"]: s["when"] for s in states} == {
        "north-america-winter": {"continent": "north-america", "season": "winter"},
        "north-winter": {"area": "north", "season": "winter"},
    }


def test_a_list_of_states_with_the_sun_and_the_clock(tmp_path):
    manifest(tmp_path / "meadow", states=[
        {"image": "morning.png", "when": {"sun": 10}},
        {"id": "late", "image": "night.png", "when": {"clock": ["22:00", "02:00"]}},
    ])
    picture(tmp_path / "meadow/morning.png")
    picture(tmp_path / "meadow/night.png")
    states = build.check(tmp_path)["adaptive"]["meadow"]["states"]
    assert [(s["id"], s["when"]) for s in states] == [("morning", {"sun": 10}), ("late", {"clock": ["22:00", "02:00"]})]


@pytest.mark.parametrize("make, message", [
    (lambda root: picture(root / "meadow/day.png"), "meadow/ has no wallpaper.json"),
    (lambda root: (root / "notes.txt").write_text("x"), "notes.txt: a picture"),
    (lambda root: picture(root / "Big Sky.png"), "Big Sky.png: a picture"),
    (lambda root: (manifest(root / "meadow", states={"pattern": "{time}.png", "complete": True}),
                   picture(root / "meadow/day.png")), "meadow: missing night.png"),
    (lambda root: (manifest(root / "meadow", states={"pattern": "{time}.png"}),
                   picture(root / "meadow/dusk.png")), "dusk.png is not named as its pattern"),
    (lambda root: (manifest(root / "meadow", states=[{"image": "day.png"}]),
                   picture(root / "meadow/day.png"), picture(root / "meadow/night.png")), "meadow/night.png is in no state"),
    (lambda root: manifest(root / "meadow", states=[{"image": "day.png"}]), "meadow: no day.png"),
    (lambda root: (manifest(root / "meadow", states=[{"image": "day.png", "when": {"weather": "rain"}}]),
                   picture(root / "meadow/day.png")), "meadow/wallpaper.json"),
])
def test_a_mistake_stops_the_build_saying_what(tmp_path, make, message):
    make(tmp_path)
    with pytest.raises(build.Mistake, match=message.replace(".", r"\.").replace("(", r"\(")):
        build.check(tmp_path)


def test_without_wallpapers_the_build_fails(tmp_path):
    (tmp_path / "in").mkdir()
    with pytest.raises(SystemExit, match="submodule"):
        build.main([str(tmp_path / "in"), str(tmp_path / "out")])
