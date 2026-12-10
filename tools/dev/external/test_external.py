"""External packages: software that ShapeBit builds and publishes in its own
repository (packages/repositories/README.md), each a folder of third-party/
with its spec and a sources file. Each Source is pinned by its hash, so a build
gets exactly what was reviewed; and a package of ShapeBit needs each."""

import re

import pytest
from testkit import package_dir

import external as discovery

PACKAGES_DIR = package_dir(__file__).parents[1] / "packages"
PACKAGES = list(discovery.recipes())


def test_external_packages_are_discovered():
    assert {p.name for p in PACKAGES} == {"ibm-plex-sans-sc-fonts", "ibm-plex-sans-jp-fonts", "ibm-plex-sans-kr-fonts", "llama-server",
                                             "sherpa-onnx", "python-securesystemslib", "python-tuf"}


def test_a_recipe_holds_its_spec_and_sources(tmp_path):
    recipe = tmp_path / "dependency"
    recipe.mkdir()
    (recipe / "dependency.spec").touch()
    with pytest.raises(ValueError, match="dependency.spec and sources"):
        list(discovery.recipes([recipe]))
    (recipe / "sources").touch()
    found = list(discovery.recipes([recipe]))
    assert found == [recipe]
    assert discovery.resolve("dependency", found) == discovery.resolve(str(recipe), found) == recipe


@pytest.mark.parametrize("changed, publish", [("third-party/upstream/sources", True),
                                              ("packages/repositories/third-party.repo", True),
                                              ("packages/speech/speech.spec", False)])
def test_a_change_to_a_recipe_triggers_publishing(monkeypatch, changed, publish):
    monkeypatch.setattr(discovery.subprocess, "check_output", lambda args: f"{changed}\0".encode())
    assert discovery.changed("before", "after") is publish


def built(package):
    """The binary packages that an external package's spec builds."""
    text = (package / f"{package.name}.spec").read_text()
    names = [package.name] if re.search(r"^%files\s*$", text, re.M) else []
    return names + [m.replace("%{name}", package.name) for m in re.findall(r"^%package\s+-n\s+(\S+)", text, re.M)]


@pytest.mark.parametrize("package", PACKAGES, ids=lambda p: p.name)
def test_a_package_of_shapebit_needs_each_external_package(package):
    needed = {name for spec in PACKAGES_DIR.glob("*/*.spec")
              for name in re.findall(r"^(?:Build)?Requires:\s*(\S+)", spec.read_text(), re.M)}
    assert needed & set(built(package)), f"no package requires any of {built(package)}"


def spec_sources(spec):
    """The file name of each Source of a spec: after `#/`, or the URL's last part."""
    text = spec.read_text()
    macros = dict(re.findall(r"^%global\s+(\S+)\s+(\S+)", text, re.M))
    macros |= {"url": re.search(r"^URL:\s*(\S+)", text, re.M | re.I)[1]}
    macros |= {"version": re.search(r"^Version:\s*(\S+)", text, re.M)[1]}

    def expand(value):
        while (expanded := re.sub(r"%\{(\w+)\}", lambda m: macros[m[1]], value)) != value:
            value = expanded
        return value

    names = []
    for url in re.findall(r"^Source\d*:\s*(\S+)", text, re.M):
        url = expand(url)
        names.append(url.split("#/", 1)[1] if "#/" in url else url.rsplit("/", 1)[1])
    return names


@pytest.mark.parametrize("package", PACKAGES, ids=lambda p: p.name)
def test_every_source_is_pinned_by_its_hash(package):
    # Fedora's format, which `sha512sum -c` reads.
    lines = (package / "sources").read_text().splitlines()
    pinned = dict(re.fullmatch(r"SHA512 \((.+)\) = ([0-9a-f]{128})", line).groups() for line in lines)
    assert sorted(pinned) == sorted(spec_sources(package / f"{package.name}.spec"))


@pytest.mark.parametrize("package", PACKAGES, ids=lambda p: p.name)
def test_bundled_code_is_declared_by_a_package_that_is_built(package):
    # Tags before the first %package belong to the main package, which is built
    # only if it has its own %files; otherwise they reach no RPM.
    spec = (package / f"{package.name}.spec").read_text()
    main = spec.split("\n%package", 1)[0]
    if re.search(r"^%files\s*$", spec, re.M) is None:
        assert "bundled(" not in main
