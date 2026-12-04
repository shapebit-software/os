#!/usr/bin/env python3
"""dev: what works on ShapeBit, never installed in an image (tools/README.md).
One program; each command is a folder beside this file, with its module, its
data, and its tests, and `dev.py COMMAND -h` explains it. make calls it in the
development image; `container`, which enters that image, and `setup`, which
prepares this computer after setup/install.sh (make setup), run on the host;
install.sh also installs the sbd launcher, which runs make (setup/sbd).

Usage: python3 tools/dev/dev.py COMMAND [ARGUMENT...]"""

import importlib
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
# Each command's folder, beside this file, whose module is named for it; and
# the repository's root, for testkit, the tests' library, which holds the machines.
sys.path[1:1] = [*(str(p) for p in sorted(HERE.iterdir()) if p.is_dir() and p.name not in ("tests", "__pycache__")),
                 str(HERE.parents[1])]

# Each command, its module, and what it does.
COMMANDS = {
    "container": ("container", "run a command in the development image (every make goal)"),
    "lint": ("lint", "lint the shell, Python, Rust, and QML's JavaScript; --qml prints QML import roots"),
    "conformance": ("conformance", "check that a package keeps to what every package keeps to"),
    "external": ("external", "list, build, check, and publish the external packages"),
    "changed": ("changed", "the packages that a change touches, for CI"),
    "translations": ("translations", "write the packages' catalogs, show how much is translated, check them"),
    "machine": ("machine", "install, boot, reach, and update the test machines"),
    "sync": ("sync", "lay this tree over a running ShapeBit's /usr, or take it away"),
    "simulate": ("simulate", "run the tree's desktop in a window, on fake system services; or hidden"),
    "shots": ("shots", "pictures of the desktop's surfaces in each language, from the hidden simulator"),
    "e2e": ("e2e", "run the end-to-end tests with openQA, or make a needle"),
    "setup": ("setup", "prepare this computer for developing ShapeBit, after setup/install.sh (make setup)"),
}


def usage():
    width = max(map(len, COMMANDS))
    lines = [f"  {name:<{width}}  {text}" for name, (_, text) in COMMANDS.items()]
    return __doc__ + "\n\nCommands:\n" + "\n".join(lines) + "\n"


def main(argv):
    if not argv or argv[0] not in COMMANDS:
        sys.exit(usage())
    module = importlib.import_module(COMMANDS[argv[0]][0])
    if argv[1:2] in (["-h"], ["--help"]):
        print(module.__doc__)
        return
    module.main(argv[1:])


main(sys.argv[1:])
