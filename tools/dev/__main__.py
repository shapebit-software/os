"""dev: what works on ShapeBit, never installed (tools/README.md). One
program; each command is a module beside this one, which `dev COMMAND -h`
explains. make calls it, in the development image, but `container`, which
enters that image from the host.

Usage: python3 tools/dev COMMAND [ARGUMENT...]"""

import importlib
import pathlib
import sys

# testkit, the tests' library, which holds the machines and the tests share.
sys.path.insert(1, str(pathlib.Path(__file__).resolve().parents[2] / "testkit" / "src"))

# Each command, its module, and what it does.
COMMANDS = {
    "container": ("container", "run a command in the development image (every make goal)"),
    "lint": ("lint", "lint the shell, Python, Rust, and QML's JavaScript; --qml prints QML import roots"),
    "conformance": ("conformance", "check that a package keeps to what every package keeps to"),
    "external": ("external", "list, build, check, and publish the external packages"),
    "changed": ("changed", "the packages that a change touches, for CI"),
    "machine": ("machine", "install, boot, reach, and update the test machines"),
    "sync": ("sync", "lay this tree over a running ShapeBit's /usr, or take it away"),
    "simulate": ("simulator.simulate", "run the tree's desktop in a window, on fake system services"),
    "e2e": ("e2e", "run the end-to-end tests with openQA, or make a needle"),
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
