"""build.py: each picture as a JPEG, and its edges, measured as tone.js
measures them."""

import importlib.util
import json

import pytest

PIL = pytest.importorskip("PIL.Image")

from testkit import package_dir  # noqa: E402

HERE = package_dir(__file__)
spec = importlib.util.spec_from_file_location("build", HERE / "pictures/build.py")
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)


def test_luminance_runs_from_black_to_white():
    assert build.luminance(0, 0, 0) == 0
    assert build.luminance(255, 255, 255) == pytest.approx(1)


def test_a_light_sky_over_dark_ground(tmp_path):
    picture = PIL.new("RGB", (480, 270), (20, 20, 20))
    picture.paste((240, 240, 240), (0, 0, 480, 135))
    picture.save(tmp_path / "sky.png")
    found = build.edges(tmp_path / "sky.png")
    assert found["Top"] > 0.8 and found["Bottom"] < 0.01
    assert found["Left"] == pytest.approx((found["Top"] + found["Bottom"]) / 2, abs=0.01)


def test_writes_each_picture_as_a_jpeg_and_measures_it(tmp_path):
    (tmp_path / "in/meadow").mkdir(parents=True)
    PIL.new("RGB", (480, 270), (255, 255, 255)).save(tmp_path / "in/white-sky.png")
    PIL.new("RGB", (480, 270), (0, 0, 0)).save(tmp_path / "in/meadow/winter-night.png")
    (tmp_path / "in/build.py").write_text("not a picture")
    build.main([str(tmp_path / "in"), str(tmp_path / "out")])
    with PIL.open(tmp_path / "out/white-sky.jpg") as picture:
        assert picture.format == "JPEG" and picture.size == (480, 270)
    assert (tmp_path / "out/meadow/winter-night.jpg").is_file()
    measured = json.loads((tmp_path / "out/backgrounds.json").read_text())
    assert sorted(measured) == ["meadow/winter-night.jpg", "white-sky.jpg"]
    assert measured["white-sky.jpg"]["Top"] == pytest.approx(1, abs=0.01)
    assert measured["meadow/winter-night.jpg"]["Top"] == pytest.approx(0, abs=0.01)


def test_without_pictures_the_build_fails(tmp_path):
    (tmp_path / "in").mkdir()
    with pytest.raises(SystemExit, match="submodule"):
        build.main([str(tmp_path / "in"), str(tmp_path / "out")])
