"""A standard package builds, tests, and packages alone: Themes, copied into an
empty folder with the texts of its licenses, as a repository of its own would
keep them, installs with its Makefile, runs its unit tests with testkit's
plugin named on the command line, and builds its RPM from its folder as a
tarball, with nothing of this tree."""

import pathlib
import shutil
import subprocess
import sys
import tarfile

import pytest
import testkit
from testkit import package_dir, sibling

pytestmark = pytest.mark.integration

HERE = package_dir(__file__)
LICENSES = HERE.parents[1] / "LICENSES"


@pytest.fixture
def alone(tmp_path):
    for tool in ("make", "rpmbuild"):
        if not shutil.which(tool):
            pytest.skip(f"{tool} is missing: run in the development image, as `make test-integration` does")
    themes = tmp_path / "themes"
    shutil.copytree(sibling("themes", __file__), themes, ignore=shutil.ignore_patterns("__pycache__"))
    (themes / "LICENSES").mkdir()
    shutil.copy(LICENSES / "LGPL-3.0-or-later.txt", themes / "LICENSES")
    return themes


def test_installs_with_its_makefile(alone, tmp_path):
    root = tmp_path / "root"
    subprocess.run(["make", "-s", "install", f"DESTDIR={root}"], cwd=alone, check=True, capture_output=True)
    assert (root / "usr/share/desktop/themes/palette.toml").is_file()
    assert (root / "usr/lib64/qt6/qml/Themes/qmldir").is_file()


def test_runs_its_unit_tests_with_the_plugin_named(alone, tmp_path):
    # An empty configuration, so that pytest finds none of this tree's.
    (tmp_path / "pytest.ini").write_text("[pytest]\n")
    # testkit, from this tree, as a standalone package installs it.
    library = pathlib.Path(testkit.__file__).resolve().parents[1]
    result = subprocess.run(
        [sys.executable, "-m", "pytest", "-c", tmp_path / "pytest.ini", "--rootdir", alone, "-p", "testkit.plugin",
         "-p", "testkit.fixtures", "-p", "no:cacheprovider", "-m", "unit", "-q", "."],
        cwd=alone, env={"PATH": "/usr/bin:/bin", "PYTHONPATH": library, "PYTHONDONTWRITEBYTECODE": "1"},
        capture_output=True, text=True)
    assert result.returncode == 0, result.stdout + result.stderr
    assert " passed" in result.stdout


def test_builds_its_rpm_from_its_folder(alone, tmp_path):
    sources = tmp_path / "SOURCES"
    sources.mkdir()
    with tarfile.open(sources / "themes.tar.gz", "w:gz") as tar:
        tar.add(alone, arcname="themes")
    subprocess.run(["rpmbuild", "-bb", "--quiet", "--define", f"_topdir {tmp_path / 'rpm'}",
                    "--define", f"_sourcedir {sources}", "--define", "image_version 1", alone / "themes.spec"],
                   check=True, capture_output=True)
    rpm, = (tmp_path / "rpm/RPMS/noarch").glob("shapebit-themes-1-*.rpm")
    files = subprocess.run(["rpm", "-qlp", rpm], capture_output=True, text=True, check=True).stdout.split()
    assert "/usr/share/desktop/themes/palette.toml" in files
    assert "/usr/lib64/qt6/qml/Themes/qmldir" in files
    assert "/usr/share/licenses/shapebit-themes/LGPL-3.0-or-later.txt" in files
