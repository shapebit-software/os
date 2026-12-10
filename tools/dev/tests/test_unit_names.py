"""Every unit of ShapeBit's is named shapebit-NAME where it is installed, and
every file names it so (AGENTS.md): its source keeps the plain name, which
only the install rules (Makefile, CMakeLists.txt) and paths of the
repository's, such as updater/os-update.timer, use.

A unit counts as named when its name appears with its suffix, an instance of
a template too (os-update@check.service); the recipes of others' software
and the catalogs are left out."""

import pathlib
import re

from testkit import package_dir, repository_files

ROOT = package_dir(__file__).parents[1]
SUFFIXES = (".service", ".socket", ".timer", ".target")
# Where the plain name is the source file's.
INSTALL_RULES = {"Makefile", "CMakeLists.txt"}


def tracked():
    return [path.as_posix() for path in repository_files(ROOT)]


def recipe(name):
    """Whether NAME is in the recipe of others' software (third-party/)."""
    return "/third-party/" in f"/{name}"


def units(names):
    """Our units' source names: a unit file of a package's, outside recipes;
    a D-Bus service file (NAME.dbus.service) is D-Bus's, named by its bus."""
    return sorted({pathlib.Path(name).name for name in names
                   if name.startswith("packages/") and name.endswith(SUFFIXES) and not recipe(name)
                   and not name.endswith(".dbus.service")})


def pattern(names):
    """A name of one of NAMES where it is not shapebit-'s: a template's
    instances too. A path before it is kept, to tell the repository's from
    others'."""
    alternatives = []
    for unit in sorted(names, key=len, reverse=True):
        stem, suffix = unit.rsplit(".", 1)
        alternatives.append(re.escape(stem) + (r"[\w%:.{}\\-]*" if stem.endswith("@") else "") + re.escape("." + suffix))
    # Not code's member of the same spelling: assistant.socket?.destroy(),
    # assistant.socket = ..., assistant.socket.connected.
    code = r"\?\.|\.[A-Za-z_]|\s*[!=]=?=?"
    # Nor the source file, by a Markdown link's target or a Python path:
    # [x](clipboard.service), HERE / "firewall.service".
    source = r"(?<!\]\()(?<!/ \")"
    return re.compile(rf"((?:[\w.-]+/)*){source}(?<![\w@.-])(?<!shapebit-)({'|'.join(alternatives)})(?![\w-])(?!{code})")


def plain_names(text, found, sources):
    """The names FOUND (pattern's) finds in TEXT that are not source paths."""
    for folder, name in found.findall(text):
        template = re.sub(r"@[^.]*", "@", name)
        if folder and (f"{folder}{name}" in sources or f"{folder}{template}" in sources):
            continue
        yield name


def test_every_unit_is_named_as_installed():
    names = tracked()
    ours = units(names)
    assert "shell.service" in ours and "os-update@.service" in ours
    sources = {"/".join(parts[start:]) for name in names if name.endswith(SUFFIXES)
               for parts in [name.split("/")] for start in range(len(parts))}
    found = pattern(ours)
    problems = []
    for name in names:
        path = pathlib.Path(name)
        if (path.name in INSTALL_RULES or path.suffix in (".po", ".png", ".svg", ".jpg") or recipe(name)
                or ROOT / path == pathlib.Path(__file__)):
            continue
        try:
            text = (ROOT / path).read_text()
        except (UnicodeDecodeError, IsADirectoryError):
            continue
        if not any(suffix in text for suffix in SUFFIXES):
            continue
        problems += [f"{name}: {unit}" for unit in sorted(set(plain_names(text, found, sources)))]
    assert not problems, "units named without shapebit-:\n" + "\n".join(problems)


def test_a_template_and_a_source_path_are_told_apart():
    sources = {"updater/os-update@.service", "os-update@.service"}
    found = list(plain_names("systemctl start os-update@check.service; updater/os-update@.service;"
                             " shapebit-os-update@check.service", pattern(["os-update@.service"]), sources))
    assert found == ["os-update@check.service"]
    files = "[shapebit-clipboard.service](clipboard.service) HERE / \"clipboard.service\""
    assert list(plain_names(files, pattern(["clipboard.service"]), set())) == []
    member = "if (assistant.socket !== own) assistant.socket?.destroy(); assistant.socket = make(); see assistant.socket."
    assert list(plain_names(member, pattern(["assistant.socket"]), set())) == ["assistant.socket"]
