"""Every spec parses as rpm reads it in the image build, with the macros of the
packages it builds with installed: rpm expands macros even in a spec's
comments, which once failed the image build on a comment that named one of
Fedora's cargo macros."""

import shutil
import subprocess

import pytest
from testing import package_dir

pytestmark = pytest.mark.integration

PACKAGES = package_dir(__file__).parent
# What the image build defines for some specs (image/Containerfile).
DEFINES = ["image_version 1", "image_revision 0", "signed_dir /nonexistent", "systemd_boot 1-1",
           "notices_licenses MIT", "cache /nonexistent",
           # The tools' specs, until they are plain folders, load the kit.
           f"shapebit_macros {package_dir(__file__) / 'src/package.macros'}",
           f"shapebit_licenses {package_dir(__file__) / 'data/licenses'}", f"packages {PACKAGES}"]
SPECS = sorted(PACKAGES.glob("*/*.spec"))


@pytest.mark.parametrize("spec", SPECS, ids=[s.parent.name for s in SPECS])
def test_every_spec_parses(spec):
    if not shutil.which("rpmspec"):
        pytest.skip("rpmspec is missing: run in the development image, as `make test-integration` does")
    options = [arg for define in DEFINES for arg in ("--define", define)]
    result = subprocess.run(["rpmspec", "-P", *options, spec], capture_output=True, text=True)
    assert result.returncode == 0 and "error:" not in result.stderr, result.stderr
