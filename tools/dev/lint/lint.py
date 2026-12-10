"""Lint every shell, Python, and Rust file in FOLDER... (default: the
repository), by its extension or its first line; a file with a #! line must be
executable. openQA's modules are left out: their API comes from
`from testapi import *`, so pyflakes cannot tell which of its names exist. Rust
files must be as rustfmt formats them (rustfmt.toml). QML's JavaScript is
checked for what its engine lacks, and a QML item's place along x mirrors in a
language written right to left (placements). The shell's QML and the QML
modules' are linted with qmllint against this checkout's modules (qml).

Usage: dev lint [FOLDER...]                   (make lint, with PACKAGE)"""

import pathlib
import re
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]


# The shell's QML imports its folders, and its extensions' modules, as
# qs.NAME, which Quickshell finds in its configuration's folder, and qmllint
# in a folder named qs; plain modules, such as Themes, it finds in the folders
# that hold them; and Translations, compiled, in packages/language/build,
# which make lint builds first.
SHELL = ROOT / "packages" / "shell" / "quickshell"


def module(folder):
    """The module that FOLDER's qmldir declares, or None."""
    qmldir = folder / "qmldir"
    if not qmldir.is_file():
        return None
    fields = next((line.split() for line in qmldir.read_text().splitlines() if line.split()[:1] == ["module"]), [])
    return fields[1] if len(fields) == 2 else None


def root(folder, name):
    """The folder to import module NAME from, when FOLDER is where Qt looks for
    it (ShapeBit.Themes in .../ShapeBit/Themes), or None."""
    parts = name.split(".")
    return folder.parents[len(parts) - 1] if list(folder.parts[-len(parts):]) == parts else None


def linted(path):
    """Whether qmllint lints PATH: the shell's QML and a QML module's, but tests."""
    if path.suffix != ".qml" or path.name.startswith("tst_"):
        return False
    name = module(path.parent)
    return path.is_relative_to(SHELL) or bool(name and (name.startswith("qs.") or root(path.parent, name)))


def qml(paths):
    """qmllint on PATHS, against this checkout's modules."""
    with tempfile.TemporaryDirectory() as folder:
        qs = pathlib.Path(folder) / "qs"
        qs.mkdir()
        imports = [ROOT / "packages" / "language" / "build"]
        for qmldir in sorted((ROOT / "packages").glob("*/**/qmldir")):
            name = module(qmldir.parent)
            if qmldir.parent.parent == SHELL:
                (qs / qmldir.parent.name).symlink_to(qmldir.parent)
            elif name and name.startswith("qs."):
                (qs / name.removeprefix("qs.")).symlink_to(qmldir.parent)
            elif name and root(qmldir.parent, name):
                imports.append(root(qmldir.parent, name))
        options = [arg for path in [folder, *dict.fromkeys(imports)] for arg in ("-I", path)]
        return subprocess.run(["qmllint-qt6", "--max-warnings", "0", "--uncreatable-type", "disable",
                               *options, *paths]).returncode == 0


def kind(path):
    """What PATH is to lint: shell, python, rust, qml, or None; and the
    problems of its #! line."""
    head = path.read_bytes()[:100].split(b"\n", 1)[0].replace(b"\0", b"").decode(errors="replace")
    problems = []
    if head.startswith("#!") and not path.stat().st_mode & 0o111:
        problems.append(f"error: {path} has a #! line but is not executable")
    if path.suffix == ".sh" or (head.startswith("#!") and ("bash" in head or head.endswith("/sh"))):
        return "shell", problems
    if path.suffix == ".py" or (head.startswith("#!") and "python" in head):
        return "python", problems
    if path.suffix == ".rs":
        return "rust", problems
    if path.suffix in (".qml", ".js"):
        return "qml", problems
    return None, problems


# An item's place along x, which LayoutMirroring does not mirror: through
# Mirror.x (packages/shell/quickshell/controls/Mirror.qml), or by a control's
# `mirrored` or LayoutMirroring.enabled, where Mirror is not; centered; or said
# to be the screen's or of content with no direction, "not mirrored", on its
# line, in the comment over it, or in the file's first comment, for all of it.
PLACEMENT = re.compile(r"^\s*x:\s")
CENTERED = re.compile(r"^\s*x:\s*\(\s*[\w.]*width\s*-\s*width\s*\)\s*/\s*2\s*$", re.IGNORECASE)


def placements(text):
    """The numbers of the lines that place an item along x and do not mirror."""
    found = []
    lines = text.splitlines()
    head = []
    for line in lines:
        if not line.strip().startswith("//"):
            break
        head.append(line)
    if any("not mirrored" in line.lower() for line in head):
        return []
    for number, line in enumerate(lines, 1):
        if not PLACEMENT.match(line) or re.search(r"Mirror\.x\(|mirrored \?|Mirroring\.enabled \?", line) \
                or CENTERED.match(line):
            continue
        said = [line]
        above = number - 2
        while above >= 0 and lines[above].strip().startswith("//"):
            said.append(lines[above])
            above -= 1
        if not any("not mirrored" in s for s in said):
            found.append(number)
    return found


def lint(folders):
    listed = subprocess.run(["git", "ls-files", "-co", "--exclude-standard", *folders],
                            capture_output=True, text=True, check=True, cwd=ROOT).stdout.split()
    files = {"shell": [], "python": [], "rust": [], "qml": []}
    ok = True
    for name in listed:
        path = ROOT / name
        if not path.is_file() or path.is_symlink():
            continue
        found, problems = kind(path)
        for problem in problems:
            print(problem, file=sys.stderr)
            ok = False
        if found:
            files[found].append(path)
    for path in files["shell"]:
        ok &= subprocess.run(["bash", "-n", path]).returncode == 0
    python = [p for p in files["python"] if "\nfrom testapi import" not in "\n" + p.read_text(errors="replace")]
    if python:
        ok &= subprocess.run([sys.executable, "-m", "pyflakes", *python]).returncode == 0
    if files["rust"]:
        ok &= subprocess.run(["rustfmt", "--check", "--edition", "2024", "--config-path", HERE / "rustfmt.toml",
                              *files["rust"]]).returncode == 0
    if any(linted(p) for p in files["qml"]):
        ok &= qml([p for p in files["qml"] if linted(p)])
    # QML's JavaScript engine lacks some of the language's newer functions.
    for path in files["qml"]:
        for number, line in enumerate(path.read_text(errors="replace").splitlines(), 1):
            if "Object.fromEntries" in line:
                print(f"error: {path}:{number}: QML's JavaScript has no Object.fromEntries", file=sys.stderr)
                ok = False
        if path.suffix == ".qml" and not path.name.startswith("tst_"):
            for number in placements(path.read_text(errors="replace")):
                print(f"error: {path}:{number}: a place along x mirrors: Mirror.x, or say why it is \"not mirrored\"",
                      file=sys.stderr)
                ok = False
    return ok


def main(argv):
    if any(arg.startswith("-") for arg in argv):
        sys.exit(__doc__)
    sys.exit(not lint(argv))
