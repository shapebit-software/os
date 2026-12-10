"""What every ShapeBit package keeps to (packages/README.md), checked on one
package, wherever it lives: in this repository or in one of its own.

- Its spec's Name is shapebit-FOLDER.
- Its Makefile installs every file but its tests, its build files, and those
  it lists in BUILD_ONLY: a file that is added but not installed would
  otherwise ship nothing, without a word. Those it lists in CONVERTED, such
  as pictures it installs in another format, are installed as something
  else: their licenses still count.
- Its spec's License tags, its subpackages' too, name exactly the licenses that
  REUSE.toml gives the files it installs, but others' license texts, the folders it lists in NOTICES.
- Its systemd units parse.
- Its spec requires each package whose QML module it imports (that module's
  qmldir, in a package beside it; NAME-shell when that package has a shell
  subpackage and the module is the extension's, qs.NAME), and each whose program it runs by its path,
  /usr/libexec/shapebit/NAME (a script or a Rust [[bin]] of a package beside
  it).
- What adds to the shell, extensions/NAME.qml in the shell's folder, comes
  with `Provides: shell-extension(NAME)`, and nothing else provides one.

Usage: dev conformance [PACKAGE_FOLDER]   (default: this folder)"""

import fnmatch
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib

ROOT = pathlib.Path(__file__).resolve().parents[3]
SKIP_DIRS = {"build", "target", "tests", "__pycache__", "LICENSES"}
BUILD_FILES = {"Makefile", "CMakeLists.txt", "Cargo.toml", "Cargo.lock"}


def plumbed():
    """The environment, with plumbing's rules for the Makefiles from this tree
    (packages/plumbing/README.md)."""
    return {**os.environ, "PLUMBING": str(ROOT / "packages/plumbing/make")}


def declared_paths(feature, variable):
    """The paths that the feature's Makefile lists in VARIABLE, as make reads
    it, with plumbing's rules: BUILD_ONLY, the files used only to build,
    CONVERTED, those installed in another form, or NOTICES, the folders of
    others' license texts."""
    if not (feature / "Makefile").is_file():
        return set()
    value = subprocess.run(["make", "-s", "--no-print-directory", "-C", feature,
                            "--eval", f"declared-paths: ; @echo $({variable})", "declared-paths"],
                           check=True, capture_output=True, text=True, env=plumbed()).stdout
    return {path.rstrip("/") for path in value.split()}


def source_files(feature):
    """Walk the package without entering generated output."""
    for directory, folders, names in os.walk(feature):
        root = pathlib.Path(directory)
        folders[:] = sorted(folder for folder in folders
                            if folder not in SKIP_DIRS and not folder.startswith("."))
        for name in sorted(names):
            if not name.startswith(".") and not is_test(root / name):
                yield root / name


def spec_of(feature):
    return feature / f"{feature.name}.spec"


def name_problems(feature):
    if re.search(rf"^Name:\s*shapebit-{re.escape(feature.name)}$", spec_of(feature).read_text(), re.M):
        return []
    return [f"{feature.name}.spec: Name is not shapebit-{feature.name}"]


def text_problems(feature):
    """Summaries and description lines that rpmlint finds too long, in the
    image build: more than 79 characters."""
    found, description = [], False
    for number, line in enumerate(spec_of(feature).read_text().splitlines(), 1):
        summary = re.match(r"Summary:\s*(.*)", line)
        description = line.startswith("%description") or (description and not line.startswith("%"))
        if (summary and len(summary[1]) > 79) or (description and not line.startswith("%") and len(line) > 79):
            found.append(f"{feature.name}.spec:{number}: longer than 79 characters")
    return found


def sources(feature):
    """The files that the feature's Makefile installs."""
    excluded = declared_paths(feature, "BUILD_ONLY")
    for path in source_files(feature):
        if (path.name not in BUILD_FILES and path.suffix not in {".spec", ".rs"}
                and path.name != "README.md" and path.relative_to(feature).as_posix() not in excluded):
            yield path


def is_test(path):
    return path.name.startswith(("test_", "tst_")) or path.name == "conftest.py"


def install(feature, destination):
    """What the feature's Makefile installs into destination."""
    subprocess.run(["make", "-C", feature, "install", f"DESTDIR={destination}", "FEDORA=45", "IMAGE_VERSION=test",
                    "IMAGE_REVISION=test"], check=True, capture_output=True, env=plumbed())
    return [p for p in pathlib.Path(destination).rglob("*") if p.is_file() and not p.is_symlink()]


def install_problems(feature):
    """Its sources that nothing installs, and its tests that are installed. A
    feature that builds otherwise, without a Makefile (the installer: CMake),
    has none."""
    if not (feature / "Makefile").exists():
        return []
    with tempfile.TemporaryDirectory() as destination:
        installed = install(feature, destination)
        data = {p.read_bytes() for p in installed}
        missing = []
        converted = declared_paths(feature, "CONVERTED")
        for path in sources(feature):
            if any(fnmatch.fnmatch(path.relative_to(feature).as_posix(), pattern) for pattern in converted):
                continue
            content = path.read_bytes()
            # os-release gets the image's version and commit appended.
            if content not in data and not any(item.startswith(content) for item in data):
                missing.append(path.relative_to(feature))
        root = pathlib.Path(destination)
        tests = [p for path in root.rglob("*") if (path.is_symlink() or path.is_file())
                 if is_test(p := path.relative_to(root)) or "tests" in p.parts]
    return ([f"{feature.name}: not installed by its Makefile: {path}" for path in missing]
            + [f"{feature.name}: a test is installed: /{path}" for path in tests])


def reuse_root(feature):
    """The folder of the REUSE.toml that gives the feature's files their licenses."""
    for folder in [feature, *feature.parents]:
        if (folder / "REUSE.toml").exists():
            return folder
    return None


def license_of(path, root):
    """The license REUSE.toml of root gives path, relative to root: the last
    annotation that matches it."""
    found = None
    for annotation in tomllib.loads((root / "REUSE.toml").read_text())["annotations"]:
        paths = annotation["path"]
        if any(pathlib.PurePosixPath(path).full_match(p) for p in ([paths] if isinstance(paths, str) else paths)):
            found = annotation["SPDX-License-Identifier"]
    return found


def declared(spec):
    """The licenses that spec's License tags name, those of its subpackages
    too, as its files are theirs together; a part named by a macro, such as
    the crates' of a Rust program, or computed, %(...), is left out."""
    terms = set()
    for line in re.findall(r"^License:\s+(.+)$", spec.read_text(), re.M):
        line = re.sub(r"%\(.*\)", "", line)
        line = re.sub(r"%\{\w+\}", "", line)
        terms |= {term.strip() for term in line.split(" AND ") if term.strip()}
    return terms


def is_notice(feature, path, notices):
    return any(path.relative_to(feature).is_relative_to(folder) for folder in notices)


def license_problems(feature):
    """A package that installs nothing of its own, such as a metapackage,
    names only its license's text."""
    root = reuse_root(feature)
    if root is None:
        return [f"{feature.name}: no REUSE.toml above it gives its files their licenses"]
    notices = declared_paths(feature, "NOTICES")
    # Its programs count as their Rust sources, which it installs compiled.
    compiled = [p for p in source_files(feature) if p.suffix == ".rs"]
    contents = [p.relative_to(root).as_posix() for p in [*sources(feature), *compiled]
                if not is_notice(feature, p, notices)]
    if not contents:
        return []
    expected, named = {license_of(path, root) for path in contents}, declared(spec_of(feature))
    if named == expected:
        return []
    return [f"{feature.name}.spec: License names {' AND '.join(sorted(named))}; its files are "
            f"{' AND '.join(sorted(expected))}"]


def units(feature):
    """Its systemd units: not D-Bus's service files, which only share the suffix."""
    return sorted(path for path in source_files(feature)
                  if path.suffix in {".service", ".timer"} and not path.name.endswith(".dbus.service"))


def unit_problems(unit):
    """Only syntax counts: the units' programs are in the image, not here."""
    if not shutil.which("systemd-analyze"):
        return []
    result = subprocess.run(["systemd-analyze", "verify", "--man=no", str(unit)], capture_output=True, text=True)
    return [f"{unit.name}: {line.strip()}" for line in result.stderr.splitlines()
            if re.search(r"Unknown (?:key|section)|Failed to parse|Invalid", line)]


def providers(feature):
    """The QML modules that the packages beside feature provide, by name:
    each qmldir's `module NAME`, and the package that installs it: a shell
    extension's (qs.NAME) its -shell subpackage, if it has one, and a plain
    module, such as Wallpaper, the package itself. Alone, in a repository of
    its own, a package has none beside it, and this checks nothing."""
    found = {}
    for qmldir in feature.parent.glob("*/**/qmldir"):
        owner = qmldir.relative_to(feature.parent).parts[0]
        match = re.search(r"^module\s+(\S+)", qmldir.read_text(), re.M)
        if match and owner != feature.name:
            spec = feature.parent / owner / f"{owner}.spec"
            shell = spec.exists() and re.search(r"^%package\s+shell$", spec.read_text(), re.M)
            found[match[1]] = f"{owner}-shell" if shell and match[1].startswith("qs.") else owner
    return found


def qml_problems(feature):
    """Each package whose QML module the feature imports, which its spec does
    not require."""
    required = set(re.findall(r"^Requires:\s*shapebit-(\S+)", spec_of(feature).read_text(), re.M))
    imported = {match for path in (path for path in source_files(feature) if path.suffix == ".qml")
                for match in re.findall(r"^\s*import\s+([A-Za-z][\w.]*)\s*$", path.read_text(), re.M)}
    return [f"{feature.name}.spec: imports the QML module {module} but does not require shapebit-{owner}"
            for module, owner in sorted(providers(feature).items()) if module in imported and owner not in required]


HELPER = re.compile(r"/usr/libexec/shapebit/([\w/.-]+)")


def helpers(feature):
    """Map package scripts and declared Cargo binaries to their owners."""
    found = {}
    for other in sorted(feature.parent.iterdir()):
        if other == feature or not other.is_dir():
            continue
        for path in sources(other):
            with path.open("rb") as stream:
                if stream.read(2) == b"#!":
                    found[path.name] = other.name
        cargo = other / "Cargo.toml"
        if cargo.exists():
            for binary in tomllib.loads(cargo.read_text()).get("bin", []):
                found[binary["name"]] = other.name
    return found


def helper_problems(feature):
    """Each package whose program the feature runs by its path, which its
    spec does not require."""
    required = set(re.findall(r"^Requires:\s*shapebit-(\S+)", spec_of(feature).read_text(), re.M))
    run = {pathlib.PurePath(match).name for path in source_files(feature)
           for match in HELPER.findall(path.read_text(errors="ignore"))}
    return [f"{feature.name}.spec: runs {name} but does not require shapebit-{owner}"
            for name, owner in sorted(helpers(feature).items()) if name in run and owner not in required]


def extension_problems(feature):
    """What it adds to the shell, extensions/NAME.qml, without `Provides:
    shell-extension(NAME)` in its spec, and what it provides so without
    adding it."""
    if not (feature / "Makefile").exists():
        return []
    with tempfile.TemporaryDirectory() as destination:
        installed = {p.stem for p in install(feature, destination)
                     if p.suffix == ".qml" and p.parent.name == "extensions" and p.parent.parent.name == "shell"}
    provided = set(re.findall(r"^Provides:\s*shell-extension\((\S+)\)", spec_of(feature).read_text(), re.M))
    return ([f"{feature.name}.spec: adds the shell extension {name} but does not provide shell-extension({name})"
             for name in sorted(installed - provided)]
            + [f"{feature.name}.spec: provides shell-extension({name}) but adds no such extension"
               for name in sorted(provided - installed)])


def problems(feature):
    feature = pathlib.Path(feature).resolve()
    found = (name_problems(feature) + text_problems(feature) + install_problems(feature) + license_problems(feature)
             + qml_problems(feature) + helper_problems(feature) + extension_problems(feature))
    for unit in units(feature):
        found += unit_problems(unit)
    return found


def main(argv):
    if len(argv) > 1:
        sys.exit(__doc__)
    found = problems(argv[0] if argv else ".")
    for problem in found:
        print(problem, file=sys.stderr)
    sys.exit(1 if found else 0)
