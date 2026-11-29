"""The tests' own tools (../../README.md): the pytest plugin that holds every
test to its level, the fixtures that tests share, and the machines that the
system tests run on; and how a test finds its package's files, wherever the
package lives: in this repository, or in one of its own."""

import pathlib

import pytest


def is_package(folder):
    """A package, with its spec, or a tool, with its list of what it runs with
    (requires)."""
    return (folder / f"{folder.name}.spec").exists() or (folder / "requires").exists()


def package_dir(test_file):
    """The folder of the package, or the tool, that the test file test_file
    belongs to: the nearest above it with a spec or a requires."""
    for folder in pathlib.Path(test_file).resolve().parents:
        if is_package(folder):
            return folder
    raise LookupError(f"{test_file}: no package folder, with a spec or a requires, above it")


def sibling(name, test_file):
    """Package name's folder, beside the package of test_file, for a test that
    reads another package's files, as its spec declares. Where the package is
    alone, in a repository of its own, the test is skipped."""
    folder = package_dir(test_file).parent / name
    if not is_package(folder):
        pytest.skip(f"needs the package {name} beside this one")
    return folder
