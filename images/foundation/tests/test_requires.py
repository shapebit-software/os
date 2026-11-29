"""What requires.sh lists: what the images install for ShapeBit's packages."""

import pathlib
import subprocess
import pytest

pytestmark = pytest.mark.integration

IMAGE = pathlib.Path(__file__).parents[1]


def requires(*args):
    result = subprocess.run([IMAGE / "requires.sh", *args], capture_output=True, text=True, check=True)
    return result.stdout.split()


def test_lists_what_the_image_packages_run_on():
    packages = requires()
    assert "hyprland" in packages
    assert packages == sorted(set(packages))
    # ShapeBit's own come from this build, and macros are the specs' own.
    assert not [p for p in packages if p.startswith("shapebit-") or "%{" in p]


def test_leaves_out_the_installer_which_is_only_on_the_medium():
    assert "cmake" not in requires("--build")
    assert "cmake" in requires("--build", "installer/installer.spec")


def test_leaves_out_the_tools_which_only_the_development_image_has():
    # A tool is a folder of tools/; those with a requires list what they run with.
    assert requires("--tools") == ["lint", "machines", "rpm", "testing"]
    assert "python3-pytest" not in requires()
    assert "python3-pytest" in requires(IMAGE.parents[1] / "tools/testing/requires")
