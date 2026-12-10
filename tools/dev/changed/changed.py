"""The packages that a change touches, so that CI checks only those
(testkit/README.md): the packages with changed files, and those that depend on
them, again and again: whose specs require them or build with them, such
as with plumbing's rules, or whose tests read their
files (packages/NAME/ in a test); every package is built, linted, and tested
with the tools (tools/), so a change to one touches every package.
A change anywhere else, such as
to the Makefile or to what all packages share, such as testkit/, touches everything; one only to
documentation touches none of them, but is checked as everything is.

Prints PACKAGE=, with the packages, or empty for every package, for
$GITHUB_ENV and make.

Usage: dev changed [BASE]   (BASE: the commit the change is from; none, or one
                            that is all zeros, as a new branch's push has,
                            compares with main)"""

import pathlib
import re
import subprocess
import sys

# The repository: this runs from it (tools/dev/changed/).
ROOT = pathlib.Path(__file__).resolve().parents[3]
PACKAGES = ROOT / "packages"


def dependents():
    """For each package, the packages that depend on it."""
    names = sorted(p.parent.name for p in PACKAGES.glob("*/*.spec"))
    graph = {name: set() for name in names}
    for name in names:
        spec = (PACKAGES / name / f"{name}.spec").read_text()
        # What it requires or builds with, such as plumbing's rules: a
        # subpackage, such as plumbing-make, is its package's.
        required = {other if other in graph else other.rsplit("-", 1)[0]
                    for other in re.findall(r"^(?:Build)?Requires:\s*shapebit-(\S+)", spec, re.M)}
        tests = [p for p in (PACKAGES / name).rglob("*")
                 if p.name.startswith(("test_", "tst_")) and p.suffix in (".py", ".qml", ".cpp")]
        read = {other for test in tests
                for match in re.findall(r"""packages/([a-z-]+)/|sibling\(["']([a-z-]+)["']""", test.read_text())
                for other in match if other}
        for other in set(required) | read:
            if other in graph and other != name:
                graph[other].add(name)
    return graph


def touched(paths, graph):
    """The packages that PATHS touch, with those that depend on them; None for
    every package."""
    found = set()
    for path in paths:
        parts = path.split("/")
        if path.endswith(".md") or parts[0] == "guide":
            continue
        if parts[0] == "tools":
            found |= set(graph)
            continue
        if parts[0] == "packages" and len(parts) > 2 and parts[1] in graph:
            found.add(parts[1])
            continue
        return None
    pending = list(found)
    while pending:
        for name in graph[pending.pop()] - found:
            found.add(name)
            pending.append(name)
    return found


def changed_paths(base):
    """The files changed since BASE, or None when it cannot tell."""
    def git(*args):
        return subprocess.run(["git", "-C", ROOT, *args], capture_output=True, text=True)

    if not base or not base.strip("0"):
        base = git("merge-base", "origin/main", "HEAD").stdout.strip()
    diff = git("diff", "--name-only", base, "HEAD") if base else None
    return diff.stdout.split() if diff and diff.returncode == 0 else None


def main(argv):
    if len(argv) > 1:
        sys.exit(__doc__)
    paths = changed_paths(argv[0] if argv else "")
    names = touched(paths, dependents()) if paths is not None else None
    print(f"PACKAGE={' '.join(sorted(names or []))}")
