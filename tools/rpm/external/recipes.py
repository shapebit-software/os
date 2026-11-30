#!/usr/bin/env python3
"""Find separately published RPM recipes inside their owning packages."""

import argparse
import os
import pathlib
import subprocess


def recipes(packages):
    for package in sorted(packages):
        if not (package / f"{package.name}.spec").is_file():
            continue
        for dirname, folders, names in os.walk(package):
            folder = pathlib.Path(dirname)
            folders[:] = sorted(child for child in folders if not child.startswith(".")
                                and child not in {"build", "target", "__pycache__"})
            if folder == package:
                continue
            for name in sorted(names):
                if not name.endswith(".spec"):
                    continue
                if name != f"{folder.name}.spec" or not (folder / "sources").is_file():
                    raise ValueError(f"{folder / name}: expected {folder.name}.spec and sources together")
                yield folder
            if f"{folder.name}.spec" in names:
                folders.clear()


def resolve(request, found):
    candidate = pathlib.Path(request)
    selected = [folder for folder in found
                if candidate.resolve() == folder.resolve() or request == folder.name]
    if len(selected) != 1:
        paths = ", ".join(map(str, selected))
        raise ValueError(f"expected one recipe for {request!r}" + (f": {paths}" if paths else ""))
    return selected[0]

def changed(base, head):
    """Check both trees so moving or removing a recipe also triggers publishing."""
    if not base or not base.strip("0"):
        return True
    try:
        diff = subprocess.check_output(["git", "diff", "--name-only", "--no-renames", "-z", base, head])
        trees = [subprocess.check_output(["git", "ls-tree", "-r", "--name-only", "-z", ref, "--", "packages"])
                 for ref in (base, head)]
    except subprocess.CalledProcessError:
        return True

    owners = {p.parent for tree in trees for name in tree.decode().split("\0")
              if (p := pathlib.PurePosixPath(name)).suffix == ".spec" and len(p.parts) > 3}
    shared = {"Makefile", "images/rpmlint.toml", ".github/workflows/third-party.yml"}
    for name in diff.decode().split("\0"):
        path = pathlib.PurePosixPath(name)
        if name in shared or path.is_relative_to("tools/rpm/external") or path.is_relative_to("packages/repositories"):
            return True
        if any(path.is_relative_to(folder) for folder in owners):
            return True
    return False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("packages", nargs="*", type=pathlib.Path)
    parser.add_argument("--resolve", metavar="NAME_OR_PATH")
    parser.add_argument("--changed", nargs=2, metavar=("BASE", "HEAD"))
    args = parser.parse_args()
    if args.changed:
        print("true" if changed(*args.changed) else "false")
        return
    try:
        found = list(recipes(args.packages or pathlib.Path("packages").glob("*")))
        if args.resolve:
            print(resolve(args.resolve, found))
        else:
            for recipe in found:
                print(recipe)
    except ValueError as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
