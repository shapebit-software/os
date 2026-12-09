"""The images' compositions: the desktop holds every package, with its
subpackages, but the installer, which is the medium's, and plumbing, which
only builds; the medium names only packages that exist; both at the image's
version."""

import pathlib
import re

IMAGES = pathlib.Path(__file__).resolve().parents[1]
PACKAGES = IMAGES.parent / "packages"


def required(spec):
    """The ShapeBit packages that spec requires, each at its own version."""
    text = spec.read_text()
    found = re.findall(r"^Requires:\s*shapebit-(\S+)(.*)$", text, re.M)
    assert all(rest.strip() == "= %{version}-%{release}" for _, rest in found), spec.name
    return {name for name, _ in found}


def subpackages():
    """Each package's subpackages, FOLDER-NAME, by its spec's %package NAME."""
    return {f"{spec.parent.name}-{name}" for spec in PACKAGES.glob("*/*.spec")
            for name in re.findall(r"^%package\s+(\S+)$", spec.read_text(), re.M)}


def test_the_desktop_holds_every_package_but_the_installer_and_plumbing():
    packages = {p.parent.name for p in PACKAGES.glob("*/*.spec")}
    assert required(IMAGES / "desktop/desktop.spec") == packages - {"installer", "plumbing"} | subpackages()


def test_the_medium_names_the_installer_and_only_packages_that_exist():
    packages = {p.parent.name for p in PACKAGES.glob("*/*.spec")}
    medium = required(IMAGES / "medium/medium.spec")
    assert "installer" in medium and medium <= packages | subpackages()
