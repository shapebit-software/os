#!/usr/bin/env python3
"""Find QML import roots for the repository's package lint targets."""

import pathlib
import sys


def paths(kind, packages):
    shell = packages / "shell" / "quickshell"
    if kind == "shell":
        return [shell]
    found = set()
    for qmldir in packages.glob("*/**/qmldir"):
        for line in qmldir.read_text().splitlines():
            fields = line.split()
            if len(fields) != 2 or fields[0] != "module":
                continue
            module = fields[1]
            if kind == "imports" and qmldir.parent.name == module and "." not in module:
                found.add(qmldir.parent.parent)
            if kind == "features" and module.startswith("qs.") and (qmldir.parent / "feature.qml").is_file():
                found.add(qmldir.parent)
            break
    return sorted(found)


if __name__ == "__main__":
    print(*paths(sys.argv[1], pathlib.Path("packages").resolve()))
