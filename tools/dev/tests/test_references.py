"""Every source path that the repository names, in a comment, a README, or
code, is there: a file moved or renamed leaves no reference behind.

A path counts when its first folder is one of the repository's, such as
speech/hearing/main.rs or packages/lock/Idle.qml; it is found when some
file's path ends with it, as a path may start at the package, at packages/,
or at the root. A Markdown link must lead to its target from its own file,
as a reader follows it. Installed paths (/usr/..., ~/.config/...,
extensions/NAME.qml), placeholders in capitals (NAME/NAME.spec), tests'
made-up files, and the recipes of others' software, which name paths in
their sources, are left out."""

import pathlib
import re

from testkit import package_dir, repository_files

ROOT = package_dir(__file__).parents[1]
EXTENSIONS = "qml|js|py|rs|lua|sh|md|cpp|hpp|h|toml|service|socket|timer|spec|json|conf|preset|target|mk"
# A relative path with a known extension, not part of a longer one, nor of an
# installed one (/usr/..., %{_datadir}/..., $HOME/...), nor a web address.
PATH = re.compile(rf"(?<![\w/.}}$~@:*%<>{{-])((?:\.\./)*[A-Za-z0-9_][\w.-]*(?:/[\w.-]+)+\.(?:{EXTENSIONS}))(?![\w/])")
LINK = re.compile(r"\]\(([^)#\s]+)(?:#[^)]*)?\)")
# Folders of the repository's that are also installed or generated ones:
# shapebit/ in /usr/share and ~/.config, and build/, the root's output.
ELSEWHERE = {"shapebit", "build"}
SKIPPED_SUFFIXES = {".po", ".png", ".svg", ".jpg", ".asc", ".txt"}


def tracked():
    return [path.as_posix() for path in repository_files(ROOT)]


def ends(names):
    """Every path that some file's path, or folder's, ends with."""
    found = set()
    for name in names:
        parts = name.split("/")
        for start in range(len(parts)):
            for end in range(start + 1, len(parts) + 1):
                found.add("/".join(parts[start:end]))
    return found


def recipes(names):
    """The folders of others' software's recipes: a spec named for its folder,
    below a package's root."""
    return {str(path.parent) + "/" for name in names if (path := pathlib.Path(name)).suffix == ".spec"
            and path.stem == path.parent.name and len(path.parts) > 3 and path.parts[0] == "packages"}


def scanned(names):
    skipped = tuple(recipes(names))
    for name in names:
        path = pathlib.Path(name)
        if (path.suffix in SKIPPED_SUFFIXES or name.startswith(("LICENSES/", *skipped))
                or path.name.startswith(("test_", "tst_", "conftest"))):
            continue
        try:
            yield path, (ROOT / path).read_text()
        except UnicodeDecodeError:
            continue


def placeholder(part):
    return re.fullmatch(r"[A-Z][A-Z_]*", part.split(".")[0]) is not None


def missing(path, text, folders, known):
    """The paths that TEXT, in the file PATH, names but that are not there."""
    for name in sorted(set(PATH.findall(text))):
        parts = name.split("/")
        if any(placeholder(part) for part in parts):
            continue
        if name.startswith("../"):
            if not (ROOT / path.parent / name).exists():
                yield name
        elif parts[0] in folders and parts[0] not in ELSEWHERE and name not in known:
            yield name
    if path.suffix == ".md":
        for link in sorted(set(LINK.findall(text))):
            if not re.match(r"[a-z]+:|/", link) and not (ROOT / path.parent / link).exists():
                yield f"[link] {link}"


def test_named_paths_are_there():
    names = tracked()
    known = ends(names)
    folders = {part for name in names for part in name.split("/")[:-1]}
    problems = [f"{path}: {name}" for path, text in scanned(names) for name in missing(path, text, folders, known)]
    assert not problems, "paths named but not there:\n" + "\n".join(problems)


def test_a_moved_file_is_caught_and_an_installed_path_is_not():
    folders = {"sound", "volume", "shell", "lock"}
    known = ends(["packages/sound/volume/Audio.qml", "packages/lock/Idle.qml"])
    text = """// as volume/Audio.qml and packages/lock/Idle.qml do, not shell/services/Audio.qml;
// installed as extensions/sound.qml, /usr/share/shapebit/shell/sound/Audio.qml, NAME/NAME.spec;
// see [the README](nowhere/README.md) and https://example.org/a/b.qml"""
    assert list(missing(pathlib.Path("packages/sound/README.md"), text, folders, known)) == [
        "shell/services/Audio.qml", "[link] nowhere/README.md"]
