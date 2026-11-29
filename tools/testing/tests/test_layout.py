"""Every test is where the convention says (../README.md): in the tests/ of
the code it tests, arranged as its package likes, named for its kind; its
markers, not its folder, say its level."""

import os
import pathlib
import re

from testing import package_dir

ROOT = package_dir(__file__).parents[1]
SKIPPED = {".git", "build", "__pycache__", "node_modules"}
# What tests/ holds, in any folders: pytest's tests, Qt's (CTest's, and the QML
# tests that the plugin runs), fixtures, and CTest's list; anything in a data/
# folder; and openQA's modules and needles, in e2e/.
TEST = re.compile(r"(test_.+\.py|tst_.+\.(cpp|qml|py)|conftest\.py|CMakeLists\.txt)$")


def files():
    for folder, folders, names in os.walk(ROOT):
        folders[:] = [f for f in folders if f not in SKIPPED]
        for name in names:
            yield pathlib.Path(folder, name).relative_to(ROOT)


def test_every_file_in_tests_is_named_for_its_kind():
    wrong = []
    for path in files():
        if "tests" not in path.parts:
            continue
        inside = path.parts[len(path.parts) - path.parts[::-1].index("tests"):]
        if inside[0] != "e2e" and "data" not in inside[:-1] and not TEST.match(inside[-1]):
            wrong.append(f"{path}: tests/ holds test_*.py, tst_*, conftest.py, CMakeLists.txt, data/, and e2e/")
    assert wrong == []


def test_no_test_is_outside_tests():
    loose = [str(p) for p in files() if re.match(r"(test_|check_|tst_)", p.name) and "tests" not in p.parts]
    assert loose == []


def test_no_check_prefix_is_left():
    assert [str(p) for p in files() if p.name.startswith("check_") and p.suffix == ".py"] == []


# What every package keeps to, so that it can move to a repository of its own
# and still build and test (../../README.md); the tools, the folders of tools/,
# read the whole repository by their nature.
TOOLS = {p.name for p in (ROOT / "tools").iterdir() if p.is_dir() and p.name != "__pycache__"}
FEATURES = sorted(p.parent for p in (ROOT / "packages").glob("*/*.spec"))


def test_a_package_builds_alone_not_with_its_neighbours():
    """A plain Makefile, which includes nothing; a standard spec, with Source0,
    and none of the old kit's macros."""
    wrong = [f"{path.relative_to(ROOT)}: includes another file"
             for path in (ROOT / "packages").glob("*/Makefile") if re.search(r"^\s*-?include\s", path.read_text(), re.M)]
    for spec in (ROOT / "packages").glob("*/*.spec"):
        text = spec.read_text()
        if not re.search(r"^Source0:", text, re.M):
            wrong.append(f"{spec.relative_to(ROOT)}: no Source0")
        if re.search(r"%\{?(shapebit_|packages\b|load:)", text):
            wrong.append(f"{spec.relative_to(ROOT)}: uses the old kit's macros")
    assert wrong == []


def test_a_tool_is_a_folder_of_tools_and_no_package():
    assert {"rpm", "lint", "testing", "machines", "dev", "sync", "simulator"} <= TOOLS
    assert [t for t in TOOLS if next((ROOT / "tools" / t).glob("*.spec"), None)] == []


def test_a_packages_files_reach_only_their_own_package():
    """No file of a package climbs above its folder with __file__: its tests
    find their package with package_dir(__file__), and another package with
    sibling(NAME, __file__)."""
    wrong = []
    for feature in FEATURES:
        for path in feature.rglob("*.py"):
            depth = len(path.relative_to(feature).parts) - 1
            for number, line in enumerate(path.read_text().splitlines(), 1):
                for up in re.findall(r"__file__\)(?:\.resolve\(\))?\.parents\[(\d+)\]", line):
                    if int(up) > depth:
                        wrong.append(f"{path.relative_to(ROOT)}:{number}: climbs out of {feature.name}/")
    assert wrong == []


# The folders of the root with code that no package installs, such as
# release/: their code may read the whole tree, but each test reaches
# only its own folder, as a package's does.
TOP = sorted(p for p in ROOT.iterdir() if p.is_dir() and not p.is_symlink()
             and not p.name.startswith(".") and p.name not in {"packages", "tools", "guide", "build", "LICENSES"})


def test_a_root_folders_tests_reach_only_their_own_folder():
    wrong = []
    for folder in TOP:
        for path in (p for tests in folder.rglob("tests") for p in tests.rglob("*.py")):
            depth = len(path.relative_to(folder).parts) - 1
            for number, line in enumerate(path.read_text().splitlines(), 1):
                for up in re.findall(r"__file__\)(?:\.resolve\(\))?\.parents\[(\d+)\]", line):
                    if int(up) > depth:
                        wrong.append(f"{path.relative_to(ROOT)}:{number}: climbs out of {folder.name}/")
    assert TOP and wrong == []


def test_make_knows_every_root_folder():
    """PACKAGE may name one, and make finds its tests (the Makefile's TOP)."""
    listed = re.search(r"^TOP := (.+)$", (ROOT / "Makefile").read_text(), re.M)[1].split()
    assert sorted(listed) == [p.name for p in TOP]


def test_the_maps_name_every_folder():
    """The root README's table names every folder of the root, and tools/'s
    every tool, so that the folders explain themselves."""
    readme = (ROOT / "README.md").read_text()
    root = {p.name for p in ROOT.iterdir() if p.is_dir() and not p.name.startswith(".") and p.name != "build"}
    assert [f for f in sorted(root) if f"| `{f}/`" not in readme] == []
    tools = (ROOT / "tools/README.md").read_text()
    assert [t for t in sorted(TOOLS) if f"[{t}/](" not in tools] == []
