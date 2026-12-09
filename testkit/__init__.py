"""testkit, the library that the tests run with (testkit/README.md): the pytest plugin that holds every
test to its level, the fixtures that tests share, and the machines that the
system tests run on; and how a test finds its package's files, wherever the
package lives: in this repository, or in one of its own."""

import os
import pathlib
import re


def is_package(folder):
    """A package, with its spec; or what only the development image runs from
    the tree: a folder of tools/, such as tools/dev, or a folder of the root
    beside packages/, such as testkit or release."""
    return folder.is_dir() and ((folder / f"{folder.name}.spec").exists() or folder.parent.name == "tools"
                                or (folder.name != "packages" and (folder.parent / "packages").is_dir()))


def package_dir(test_file):
    """The folder of the package, or of tools/dev, testkit, or another folder of
    the root, that the test file test_file belongs to: the nearest above it
    that is_package."""
    for folder in pathlib.Path(test_file).resolve().parents:
        if is_package(folder):
            return folder
    raise LookupError(f"{test_file}: no package folder above it")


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


# What no walk of the repository enters: its history, what tools make, and
# what editors keep.
NOT_SOURCES = {".git", "build", "__pycache__", "node_modules", "target", ".vscode", ".idea"}


def repository_files(root):
    """The repository's own files, as paths relative to root, without its
    output: root's build/ (images/build/ is code) and what a folder's own
    .gitignore names, such as packages/language/build."""
    for folder, folders, names in os.walk(root):
        ignored = ignored_names(pathlib.Path(folder), root)
        folders[:] = [f for f in folders if f not in ignored
                      and (f not in NOT_SOURCES or (f == "build" and folder != str(root)))]
        for name in names:
            if name not in ignored:
                yield pathlib.Path(folder, name).relative_to(root)


def ignored_names(folder, root=None):
    """The plain names, without patterns, that FOLDER's own .gitignore lists;
    none for root, whose .gitignore names what each computer keeps."""
    ignore = folder / ".gitignore"
    if folder == root or not ignore.exists():
        return set()
    lines = (line.strip() for line in ignore.read_text().splitlines())
    return {line.rstrip("/") for line in lines
            if line and not line.startswith(("#", "!")) and not re.search(r"[*?\[/]", line.rstrip("/"))}
