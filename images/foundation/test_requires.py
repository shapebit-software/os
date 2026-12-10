"""What requires.sh lists: what the images install for ShapeBit's packages."""

import pathlib
import subprocess
import pytest

pytestmark = pytest.mark.integration

IMAGE = pathlib.Path(__file__).parent


def requires(*args):
    result = subprocess.run([IMAGE / "requires.sh", *args], capture_output=True, text=True, check=True)
    return result.stdout.splitlines()


def test_lists_what_the_image_packages_run_on():
    packages = requires()
    assert "hyprland" in packages
    assert packages == sorted(set(packages))
    # ShapeBit's own come from this build, and macros are the specs' own.
    assert not [p for p in packages if p.startswith("shapebit-") or "%{" in p]


def test_leaves_out_the_installer_which_is_only_on_the_medium():
    # The installer alone builds with Ninja; CMake builds language's module too.
    assert "ninja-build" not in requires("--build")
    assert "ninja-build" in requires("--build", "installer/installer.spec")


def test_leaves_out_what_only_the_development_image_has():
    # Its composition lists what dev and the tests run with.
    assert "python3-pytest" not in requires()
    assert "python3-pytest" in requires(IMAGE.parent / "development/development.spec")


@pytest.mark.parametrize("available", [True, False])
def test_checks_the_full_versioned_requirement(tmp_path, monkeypatch, available):
    spec = tmp_path / "example.spec"
    spec.write_text("Requires:       example >= 1.6.0\n")
    assert requires(spec) == ["example >= 1.6.0"]
    dnf = tmp_path / "dnf"
    dnf.write_text(
        '#!/bin/bash\n'
        '[[ ${!#} == "--whatprovides=example >= 1.6.0" ]] || exit 1\n'
        + ('echo example-1.6.0-1.noarch\n' if available else '')
    )
    dnf.chmod(0o755)
    monkeypatch.setenv("PATH", str(tmp_path), prepend=":")
    monkeypatch.setenv("FEDORA_VERSION", "45")

    result = subprocess.run([IMAGE / "requires.sh", "--check", spec], capture_output=True, text=True)

    if available:
        assert result.returncode == 0, result.stderr
    else:
        assert result.returncode == 1
        assert result.stderr == f"error: {spec}: no package example >= 1.6.0\n"
