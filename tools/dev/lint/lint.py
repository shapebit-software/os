"""Lint every shell, Python, and Rust file in FOLDER... (default: the
repository), by its extension or its first line; a file with a #! line must be
executable. openQA's modules are left out: their API comes from
`from testapi import *`, so pyflakes cannot tell which of its names exist. Rust
files must be as rustfmt formats them (rustfmt.toml). QML's JavaScript is
checked for what its engine lacks.

With --qml shell|imports|extensions, print the folders that a package's QML lint
imports from this checkout: the shell's Quickshell configuration, the folders
of plain QML modules, such as Colors, and the extensions' qs.NAME modules.

Usage: dev lint [FOLDER...]                   (make lint, with PACKAGE)
       dev lint --qml shell|imports|extensions"""

import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]


def qml_roots(kind, packages=ROOT / "packages"):
    """The QML import roots of KIND in PACKAGES."""
    if kind == "shell":
        return [packages / "shell" / "quickshell"]
    found = set()
    for qmldir in packages.glob("*/**/qmldir"):
        fields = next((line.split() for line in qmldir.read_text().splitlines()
                       if line.split()[:1] == ["module"]), [])
        if len(fields) != 2:
            continue
        module = fields[1]
        if kind == "imports" and qmldir.parent.name == module and "." not in module:
            found.add(qmldir.parent.parent)
        if kind == "extensions" and module.startswith("qs.") and (qmldir.parent / "extension.qml").is_file():
            found.add(qmldir.parent)
    return sorted(found)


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
    # QML's JavaScript engine lacks some of the language's newer functions.
    for path in files["qml"]:
        for number, line in enumerate(path.read_text(errors="replace").splitlines(), 1):
            if "Object.fromEntries" in line:
                print(f"error: {path}:{number}: QML's JavaScript has no Object.fromEntries", file=sys.stderr)
                ok = False
    return ok


def main(argv):
    if argv[:1] == ["--qml"]:
        if len(argv) != 2 or argv[1] not in ("shell", "imports", "extensions"):
            sys.exit(__doc__)
        print(*qml_roots(argv[1]))
        return
    if any(arg.startswith("-") for arg in argv):
        sys.exit(__doc__)
    sys.exit(not lint(argv))
