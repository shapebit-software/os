"""The testing library (testing/README.md): the pytest plugin that holds every
test to its level, the fixtures that tests share, and the machines that the
system tests run on; and how a test finds its package's files, wherever the
package lives: in this repository, or in one of its own."""

import pathlib


def is_package(folder):
    """A package, with its spec; or a part that only the development image
    has, such as tools/dev or testing, with its `requires` list instead."""
    return (folder / f"{folder.name}.spec").exists() or (folder / "requires").is_file()


def package_dir(test_file):
    """The folder of the package, or of tools/dev or testing, that the test
    file test_file belongs to: the nearest above it with a spec or a `requires`."""
    for folder in pathlib.Path(test_file).resolve().parents:
        if is_package(folder):
            return folder
    raise LookupError(f"{test_file}: no package folder, with a spec or a requires, above it")


def sibling(name, test_file):
    """Package name's folder, beside the package of test_file, for a test that
    reads another package's files, as its spec declares. Where the package is
    alone, in a repository of its own, the test is skipped."""
    here = package_dir(test_file)
    # Beside it, or, for tools/dev, which reads every package, in packages/.
    for folder in (here.parent / name, here.parents[1] / "packages" / name):
        if is_package(folder):
            return folder
    # Here, so that the machines, which dev runs too, need no pytest.
    import pytest
    pytest.skip(f"needs the package {name} beside this one")
