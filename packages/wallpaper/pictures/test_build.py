"""build.py: the repository's wallpapers installed as JPEGs with previews,
and the index; a stray file, or none, stops the build."""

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


def test_a_picture_and_an_adaptive_wallpaper_are_installed(tmp_path):
    source, out = tmp_path / "in", tmp_path / "out"
    picture(source / "white-sky.png")
    (source / "LICENSE").write_text("license")
    (source / "meadow").mkdir()
    (source / "meadow/wallpaper.json").write_text(json.dumps(
        {"version": 1, "title": "Meadow", "states": {"pattern": "meadow-{time}.png", "complete": True}}))
    picture(source / "meadow/meadow-day.png")
    picture(source / "meadow/meadow-night.png", (0, 0, 0))
    build.main([str(source), str(out)])
    with PIL.open(out / "white-sky.jpg") as jpeg:
        assert jpeg.format == "JPEG" and jpeg.size == (480, 270)
    assert (out / "previews/white-sky.jpg").is_file()
    index = json.loads((out / "backgrounds.json").read_text())
    assert index["pictures"]["white-sky"]["title"] == "White Sky"
    assert index["pictures"]["white-sky"]["file"] == "white-sky.jpg"
    assert index["pictures"]["white-sky"]["edges"]["Top"] == pytest.approx(1, abs=0.01)
    states = index["adaptive"]["meadow"]["states"]
    assert [(s["id"], s["when"], s["file"], s["preview"]) for s in states] == [
        ("meadow-day", {"time": "day"}, "meadow/meadow-day.jpg", "previews/meadow/meadow-day.jpg"),
        ("meadow-night", {"time": "night"}, "meadow/meadow-night.jpg", "previews/meadow/meadow-night.jpg"),
    ]
    assert states[1]["edges"]["Top"] == pytest.approx(0, abs=0.01)


def test_a_clip_is_installed_as_it_is(tmp_path):
    source, out = tmp_path / "in", tmp_path / "out"
    (source / "meadow").mkdir(parents=True)
    (source / "meadow/wallpaper.json").write_text(json.dumps({"version": 1, "title": "Meadow",
        "states": {"pattern": "{time}.png"},
        "transitions": {"between": [{"from": {"time": "day"}, "to": {"time": "night"}, "video": "sunset.webm"}]}}))
    picture(source / "meadow/day.png")
    picture(source / "meadow/night.png")
    (source / "meadow/sunset.webm").write_bytes(b"\x1a\x45\xdf\xa3" + bytes(16))
    build.main([str(source), str(out)])
    assert (out / "meadow/sunset.webm").read_bytes() == (source / "meadow/sunset.webm").read_bytes()
    index = json.loads((out / "backgrounds.json").read_text())
    assert index["adaptive"]["meadow"]["transitions"]["between"][0]["video"] == "meadow/sunset.webm"


def test_a_moving_state_is_installed_with_its_poster(tmp_path):
    source, out = tmp_path / "in", tmp_path / "out"
    (source / "sea").mkdir(parents=True)
    (source / "sea/wallpaper.json").write_text(json.dumps({"version": 1, "title": "Sea",
        "states": [{"id": "waves", "animation": "waves.webp"}]}))
    frames = [PIL.new("RGB", (160, 90), (0, 0, 40 * i)) for i in range(3)]
    frames[0].save(source / "sea/waves.webp", save_all=True, append_images=frames[1:], duration=100, loop=0)
    build.main([str(source), str(out)])
    state = json.loads((out / "backgrounds.json").read_text())["adaptive"]["sea"]["states"][0]
    assert state["file"] == "sea/waves.jpg" and (out / "sea/waves.jpg").is_file()
    assert state["motion"] == {"kind": "animation", "file": "sea/waves.webp"}
    assert (out / "sea/waves.webp").read_bytes() == (source / "sea/waves.webp").read_bytes()
    assert (out / "previews/sea/waves.jpg").is_file()


@pytest.mark.parametrize("name", ["notes.txt", "Big Sky.png"])
def test_a_stray_file_stops_the_build(tmp_path, name):
    picture(tmp_path / "pebbles.png")
    (tmp_path / name).write_text("x")
    with pytest.raises(build.manifest.Mistake, match=name.replace(".", r"\.")):
        build.check(tmp_path)


def test_without_wallpapers_the_build_fails(tmp_path):
    (tmp_path / "in").mkdir()
    with pytest.raises(SystemExit, match="submodule"):
        build.main([str(tmp_path / "in"), str(tmp_path / "out")])
