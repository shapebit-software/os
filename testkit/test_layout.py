"""Where tests are (AGENTS.md): beside the file or program they test, or, for
a test of the whole, in its folder's tests/; and standalone package
boundaries."""

import re

from testkit import ignored_names, package_dir, repository_files

ROOT = package_dir(__file__).parent
# What tests/ holds: pytest's tests, Qt's (CTest's, and the QML tests that the
# plugin runs), fixtures, and CTest's list; and their data, but no other code.
# The root's e2e/ is openQA's, whose tests/ holds its modules.
TEST = re.compile(r"(test_.+\.py|tst_.+\.(cpp|qml|py)|conftest\.py|CMakeLists\.txt)$")


def files():
    return repository_files(ROOT)


def test_every_file_in_tests_is_named_for_its_kind():
    wrong = []
    for path in files():
        if "tests" not in path.parts or path.parts[0] == "e2e":
            continue
        inside = path.parts[len(path.parts) - path.parts[::-1].index("tests"):]
        if path.suffix in (".py", ".cpp") and not TEST.match(inside[-1]):
            wrong.append(f"{path}: tests/ holds test_*.py, tst_*, conftest.py, CMakeLists.txt, and their data")
    assert wrong == []


def test_a_test_beside_code_is_named_for_its_kind():
    """A test of one file or program sits beside it (AGENTS.md); there, only
    pytest's and Qt's names mark it as a test, never a folder."""
    wrong = [str(p) for p in files() if "tests" not in p.parts and p.parts[0] != "e2e"
             and re.match(r"(test|tst)[-.]", p.name)]
    assert wrong == []


def test_no_check_prefix_is_left():
    assert [str(p) for p in files() if p.name.startswith("check_") and p.suffix == ".py"] == []


# What every package keeps to, so that it can move to a repository of its own
# and still build and test (../../README.md); the tools, the folders of tools/,
# read the whole repository by their nature.
TOOLS = {p.name for p in (ROOT / "tools").iterdir() if p.is_dir() and p.name != "__pycache__"}
FEATURES = sorted(p.parent for p in (ROOT / "packages").glob("*/*.spec"))


# The one include a Makefile has: plumbing's rules, from PLUMBING or where
# shapebit-plumbing-make installs them (packages/README.md).
PLUMBING_INCLUDE = "include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk"


def test_a_package_builds_alone_not_with_its_neighbours():
    """A Makefile that includes only plumbing's rules, which its spec
    BuildRequires; a standard spec, with Source0, and none of the old kit's
    macros."""
    wrong = []
    for path in (ROOT / "packages").glob("*/Makefile"):
        text = path.read_text()
        includes = re.findall(r"^\s*-?include\s.*$", text, re.M)
        if path.parent.name == "plumbing":
            continue
        if includes != [PLUMBING_INCLUDE]:
            wrong.append(f"{path.relative_to(ROOT)}: includes {includes}, not only plumbing's rules")
        spec = path.parent / f"{path.parent.name}.spec"
        if not re.search(r"^BuildRequires:\s*shapebit-plumbing-make\b", spec.read_text(), re.M):
            wrong.append(f"{spec.relative_to(ROOT)}: does not BuildRequire shapebit-plumbing-make")
    for spec in (ROOT / "packages").glob("*/*.spec"):
        text = spec.read_text()
        if not re.search(r"^Source0:", text, re.M):
            wrong.append(f"{spec.relative_to(ROOT)}: no Source0")
        if re.search(r"%\{?(shapebit_|packages\b|load:)", text):
            wrong.append(f"{spec.relative_to(ROOT)}: uses the old kit's macros")
    assert wrong == []


def test_the_tools_are_the_program_dev_and_no_package():
    assert TOOLS == {"dev"}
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
             and not p.name.startswith(".") and p.name not in {"packages", "third-party", "tools", "guide", "build", "LICENSES"})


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


# Folders whose single file a tool names: Claude Code's, GitHub's actions, the agents' skills,
# Cargo's settings, a package's license notices, and systemd's drop-ins.
ONE_FILE = re.compile(r"^(\.claude|\.github/actions/[^/]+|\.agents/skills/[^/]+|packages/[^/]+/\.cargo"
                      r"|packages/licenses/notices/[^/]+|.*\.d)$")


def test_no_folder_holds_a_single_file():
    """A single file stays where its folder would be (AGENTS.md)."""
    by_folder, folders = {}, set()
    for path in files():
        by_folder.setdefault(path.parent.as_posix(), []).append(path)
        folders.update(parent.as_posix() for parent in path.parents[1:])
    alone = [folder for folder, names in by_folder.items()
             if folder != "." and len(names) == 1 and folder not in folders and not ONE_FILE.match(folder)]
    assert sorted(alone) == []


def test_what_a_packages_gitignore_names_is_its_output_not_its_files(tmp_path):
    (tmp_path / ".gitignore").write_text("# The module as built.\nbuild\ntarget/\nkeys/plugin.so\n*.o\n")
    assert ignored_names(tmp_path) == {"build", "target"}


def test_a_shell_extension_is_in_its_packages_shell_extension_folder():
    """What a package adds to the shell is in its shell-extension/, even when that is all
    it is (packages/README.md); the shell itself has its own layout."""
    wrong = [str(p) for p in files() if p.name == "extension.qml" and p.parts[0] == "packages"
             and p.parts[1] != "shell" and p.parts[2:] != ("shell-extension", "extension.qml")]
    assert wrong == []


def test_a_spec_is_a_packages_or_a_recipes():
    """A spec is a package's, at its root, or a recipe's of software that
    Fedora lacks, in third-party/NAME/ (third-party/README.md)."""
    wrong = [str(p) for p in files() if p.suffix == ".spec" and p.parts[0] in {"packages", "third-party"}
             and (len(p.parts) != 3 or p.name != f"{p.parts[1]}.spec")]
    assert wrong == []


def test_a_shared_qml_module_is_in_its_packages_qml_library_folder():
    """A module that other packages import, ShapeBit.NAME, is in
    qml-library/ShapeBit/NAME/, the folders Qt finds it by (packages/README.md)."""
    wrong = []
    for path in files():
        if path.name == "qmldir" and path.parts[0] == "packages":
            module = re.search(r"^module (ShapeBit\.\w+)$", (ROOT / path).read_text(), re.M)
            if module and path.parts[2:-1] != ("qml-library", *module[1].split(".")):
                wrong.append(str(path))
    assert wrong == []


def test_a_qml_file_imports_its_module_for_the_types_of_its_other_folders():
    """A QML file of a module's root sees the types of the root; a file of
    one of its folders, which the qmldir lists, sees none of the module's,
    not even its neighbours': it imports the module for them, as the root
    does for a folder's. Files of conversation/ that used their neighbours
    without the import kept the whole assistant from loading."""
    wrong = []
    for qmldir in (ROOT / p for p in files() if p.name == "qmldir"):
        listed = qmldir.read_text()
        module = re.search(r"^module (\S+)", listed, re.M)
        if not module:
            continue
        where = {}
        for line in listed.splitlines():
            words = line.split()
            if len(words) >= 2 and words[-1].endswith(".qml"):
                where[words[1] if words[0] == "singleton" else words[0]] = (qmldir.parent / words[-1]).parent
        importing = re.compile(rf"^import {re.escape(module.group(1))}\s*$", re.M)
        # A QML test runs from a copy beside its code, outside the shell.
        for qml in (q for q in qmldir.parent.rglob("*.qml") if not q.name.startswith("tst_")):
            text = qml.read_text()
            if importing.search(text):
                continue
            code = re.sub(r"\"[^\"\n]*\"|'[^'\n]*'|`[^`]*`", "", re.sub(r"//.*", "", text))
            used = sorted(name for name, folder in where.items()
                          if name != qml.stem and (folder != qml.parent or folder != qmldir.parent)
                          and re.search(rf"\b{name}\b", code))
            if used:
                wrong.append(f"{qml.relative_to(ROOT)}: {', '.join(used)}")
    assert wrong == []
