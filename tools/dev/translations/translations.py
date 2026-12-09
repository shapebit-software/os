"""The packages' translations (packages/language/README.md): each package's
catalogs, gettext .po files in its translations/ folder, one a language, and
en.po with only plural forms.

  update  writes the catalogs from the package's QML, JavaScript, and C++
          (lupdate), the descriptions of its keyboard shortcuts in its Lua
          (shortcuts.bind and describe), in the context "shortcuts", which
          the shell's list of them translates in, and its helpers' messages
          (xgettext): Python's _() and N_(), Rust's tr(), without a
          context, keeping what is
          translated; a message whose English changed keeps its translation
          as a draft, beside the English it had (msgmerge --previous); a
          package with no strings gets none, and en.po goes when the package
          has no plural forms in QML.
  status  how much of each language is reviewed, and how much is drafts,
          by package.
  check   what CI fails on: catalogs that msgfmt finds broken (syntax, %1
          arguments that do not match, a wrong number of plural forms), and an
          extension.qml with strings but no `pragma Translator` naming the
          extension, which its package installs as extensions/NAME.qml: Qt
          looks a string up by the name of the file it runs from; and a spec
          that does not list its compiled catalogs, NAME.qm and, for its
          helpers, NAME.mo, which rpmbuild would find only in the image.
          Missing translations never fail.

Usage: dev translations update|status|check [FOLDER...]   (packages/NAME; none: every package)"""

import pathlib
import re
import subprocess
import sys
import tempfile

# The repository: this runs from it (tools/dev/translations/).
ROOT = pathlib.Path(__file__).resolve().parents[3]
PACKAGES = ROOT / "packages"
# The languages ShapeBit is translated into, beside English, the source text
# (packages/apps/flatpak/app-install's LANGUAGES too).
LANGUAGES = ("zh_CN", "es", "ar", "fr", "ru", "pt_BR", "id", "ja", "ko", "tr", "de", "it", "pl", "bg")
SOURCES = {".qml", ".js", ".cpp", ".hpp", ".h"}
SKIP = {"build", "target", "tests", "translations", "__pycache__"}
MARKED = re.compile(r"\b(qsTr|qsTranslate|qsTrId|QT_TR_NOOP|QT_TRANSLATE_NOOP|QT_TRID_NOOP|tr)\s*\(")
# A Python helper's: _() translates, N_() only marks, ngettext() counts.
PYTHON_MARKED = re.compile(r"(?<![\w.])(_|N_|ngettext)\(")
# A catalog's header where no lupdate writes one: a package with only Python.
# Qt orders the forms the same way (lrelease ignores the header).
PLURALS = {"zh_CN": "nplurals=1; plural=0;",
           "es": "nplurals=2; plural=(n != 1);",
           "ar": "nplurals=6; plural=(n==0 ? 0 : n==1 ? 1 : n==2 ? 2 : n%100>=3 && n%100<=10 ? 3 : n%100>=11 ? 4 : 5);",
           "fr": "nplurals=2; plural=(n > 1);",
           "ru": "nplurals=3; plural=(n%10==1 && n%100!=11 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);",
           "pl": "nplurals=3; plural=(n==1 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);",
           "pt_BR": "nplurals=2; plural=(n > 1);",
           "id": "nplurals=1; plural=0;",
           "ja": "nplurals=1; plural=0;",
           "ko": "nplurals=1; plural=0;",
           "tr": "nplurals=1; plural=0;",
           "de": "nplurals=2; plural=(n != 1);",
           "it": "nplurals=2; plural=(n != 1);",
           "bg": "nplurals=2; plural=(n != 1);"}
# A shortcut's description: the second argument of bind or describe.
DESCRIBED = re.compile(r'\b(?:bind|describe)\(\s*[^,()]+(?:\([^()]*\))?[^,()]*,\s*"((?:[^"\\]|\\.)*)"')


def python(path):
    """A Python module, or a program in Python, which has no suffix."""
    if path.suffix or not path.is_file():
        return path.suffix == ".py"
    with path.open("rb") as file:
        first = file.readline()
    return first.startswith(b"#!") and b"python3" in first


def rust(path):
    """A Rust source file."""
    return path.suffix == ".rs"


def helper(path):
    """A helper's source, which xgettext reads: Python's or Rust's."""
    return python(path) or rust(path)


def sources(package):
    """The files of PACKAGE whose strings are translated: its QML,
    JavaScript, C++, Python, and Rust, but tests and what is built."""
    for path in sorted(package.rglob("*")):
        parts = path.relative_to(package).parts
        if (path.is_file() and not SKIP & set(parts[:-1]) and not path.name.startswith(("tst_", "test_", "conftest"))
                and (path.suffix in SOURCES or helper(path))):
            yield path


def marked(paths):
    """Those of PATHS with a string marked for translation."""
    return [p for p in paths if (PYTHON_MARKED if python(p) else MARKED).search(p.read_text(errors="replace"))]


def header(language):
    return ('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n'
            f'"Language: {language}\\n"\n"Plural-Forms: {PLURALS[language]}\\n"\n')


ESCAPES = {"n": "\n", "t": "\t", '"': '"', "\\": "\\"}


def descriptions(package):
    """The descriptions of PACKAGE's keyboard shortcuts, in its Lua."""
    found = []
    for path in sorted(package.rglob("*.lua")):
        if not SKIP & set(path.relative_to(package).parts[:-1]):
            for description in DESCRIBED.findall(path.read_text()):
                if description not in found:
                    found.append(description)
    return found


def unquote(text):
    """A .po string's text, its escapes (\\n, \\t, \\", \\\\) read."""
    return re.sub(r"\\(.)", lambda m: ESCAPES.get(m[1], m[0]), text)


def entries(po):
    """Each message of a .po file, the header and obsolete ones aside: a dict of
    its fields (msgctxt, msgid, msgid_plural, msgstr or msgstr[N]) and fuzzy."""
    for block in re.split(r"\n\s*\n", po):
        lines = [l for l in block.splitlines() if l.strip() and not l.startswith("#~")]
        fields, key, fuzzy = {}, None, False
        for line in lines:
            if line.startswith("#,") and "fuzzy" in line:
                fuzzy = True
            elif line.startswith("#"):
                continue
            elif line.startswith('"') and key:
                fields[key] += unquote(line.strip()[1:-1])
            else:
                match = re.match(r'(\w+(?:\[\d+\])?)\s+"(.*)"$', line)
                if match:
                    key = match[1]
                    fields[key] = unquote(match[2])
        if fields.get("msgid"):
            yield {**fields, "fuzzy": fuzzy}


def counts(po):
    """(translated, total) of a .po file: a message is translated if no form
    of it is empty and it is not fuzzy."""
    messages = list(entries(po))
    done = sum(1 for m in messages if not m["fuzzy"]
               and all(v for k, v in m.items() if k.startswith("msgstr")))
    return done, len(messages)


def drafts(po):
    """The messages of a .po file that are drafts: fuzzy, and filled in. An
    AI's translations are drafts until a person reviews them (AGENTS.md);
    they show in the OS meanwhile."""
    return sum(1 for m in entries(po) if m["fuzzy"] and all(v for k, v in m.items() if k.startswith("msgstr")))


def build_problems(package):
    """A package compiles its drafts too: lrelease without -nounfinished,
    msgfmt with --use-fuzzy."""
    problems = []
    for path in [package / "Makefile", package / f"{package.name}.spec", *package.glob("*/CMakeLists.txt")]:
        if not path.exists():
            continue
        for number, line in enumerate(path.read_text().splitlines(), 1):
            if "lrelease" in line and "-nounfinished" in line or "msgfmt " in line and "-o " in line and "--use-fuzzy" not in line:
                problems.append(f"{path.relative_to(package.parent.parent)}:{number}: leaves out the drafts (packages/language/README.md)")
    return problems


def pragma_problems(path):
    """An extension.qml with strings needs `pragma Translator: "NAME"`, NAME
    the extension's, as it is installed as extensions/NAME.qml."""
    text = path.read_text()
    if path.name != "extension.qml" or not MARKED.search(text):
        return []
    name = re.search(r'^\s*name:\s*"([^"]+)"', text, re.M)
    pragma = re.search(r'^pragma Translator:\s*"([^"]+)"', text, re.M)
    if name and (not pragma or pragma[1] != name[1]):
        shown = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
        return [f"{shown}: its strings need `pragma Translator: \"{name[1]}\"` (installed as {name[1]}.qml)"]
    return []


def update(package):
    found = marked(list(sources(package)))
    files = [p.relative_to(package).as_posix() for p in found if not helper(p)]
    helpers = [p for p in found if helper(p)]
    folder = package / "translations"
    shortcuts = descriptions(package)
    if not files and not shortcuts and not helpers:
        return
    folder.mkdir(exist_ok=True)
    # What is translated, before lupdate leaves out the helpers' messages.
    before = {language: po.read_text() for language in LANGUAGES if (po := folder / f"{language}.po").exists()}
    if files or shortcuts:
        # The shortcuts' descriptions, as lupdate reads strings to translate.
        listed = folder / "shortcuts.js"
        if shortcuts:
            listed.write_text("".join(f'QT_TRANSLATE_NOOP("shortcuts", "{d}");\n' for d in shortcuts))
            files.append(listed.relative_to(package).as_posix())
        try:
            lupdate(package, files)
        finally:
            listed.unlink(missing_ok=True)
    else:
        for language in LANGUAGES:
            (folder / f"{language}.po").write_text(header(language))
        (folder / "en.po").unlink(missing_ok=True)
    if helpers:
        xgettext(package, helpers, before)
    keep(package, before)


def keep(package, before):
    """Gives a message whose English changed the translation it had, as a
    draft, with the English it had (#| msgid): a reviewer then fixes only
    what changed, and no reviewed translation is lost."""
    folder = package / "translations"
    with tempfile.TemporaryDirectory() as temporary:
        for language, text in before.items():
            po = folder / f"{language}.po"
            if not po.exists():
                continue
            old = pathlib.Path(temporary) / f"{language}.po"
            old.write_text(text)
            subprocess.run(["msgmerge", "--quiet", "--previous", "--no-location", "--no-wrap",
                            "-o", po, old, po], check=True)
            subprocess.run(["msgattrib", "--no-obsolete", "--no-wrap", "-o", po, po], check=True)


def xgettext(package, files, before):
    """Adds the helpers' messages to the catalogs lupdate wrote, with the
    translations they had (before)."""
    folder = package / "translations"
    with tempfile.TemporaryDirectory() as temporary:
        temporary = pathlib.Path(temporary)
        template = temporary / "helpers.pot"
        # Python's _() translates, N_() only marks, ngettext() counts; Rust's
        # tr() alone translates (portal/backend/translations.rs).
        kinds = [(["--language=Python", "--keyword=_", "--keyword=N_", "--keyword=ngettext:1,2"],
                  [f for f in files if python(f)]),
                 (["--language=Rust", "--keyword", "--keyword=tr"], [f for f in files if rust(f)])]
        for options, some in kinds:
            if some:
                joined = ["--join-existing"] if template.exists() else []
                subprocess.run(["xgettext", *options, *joined, "--from-code=UTF-8", "--no-location", "--no-wrap",
                                "-o", template, *some], check=True)
        if not template.exists():
            return
        for language in LANGUAGES:
            old, merged, po = temporary / f"old-{language}.po", temporary / f"{language}.po", folder / f"{language}.po"
            old.write_text(before.get(language) or header(language))
            # Exact matches only: a QML message has a context, a helper's none.
            subprocess.run(["msgmerge", "--quiet", "--no-fuzzy-matching", "--no-location", "--no-wrap",
                            "-o", merged, old, template], check=True)
            subprocess.run(["msgattrib", "--no-obsolete", "--no-wrap", "-o", merged, merged], check=True)
            subprocess.run(["msgcat", "--use-first", "--no-location", "--no-wrap", "-o", po, po, merged], check=True)


def lupdate(package, files):
    folder = package / "translations"
    # Without the files' lines, which change with every edit; //: comments
    # say where a string appears.
    common = ["lupdate-qt6", "-silent", "-no-obsolete", "-locations", "none", *files]
    for language in LANGUAGES:
        subprocess.run([*common, "-target-language", language, "-ts", f"translations/{language}.po"], cwd=package, check=True)
    english = folder / "en.po"
    subprocess.run([*common, "-pluralonly", "-target-language", "en", "-ts", "translations/en.po"], cwd=package, check=True)
    if counts(english.read_text())[1] == 0:
        english.unlink()
    # Qt writes the lines into a .po whatever -locations says.
    for po in folder.glob("*.po"):
        po.write_text(without_locations(po.read_text()))


def without_locations(text):
    return "".join(line for line in text.splitlines(keepends=True) if not line.startswith("#: "))


def status(packages):
    rows = []
    totals = {language: [0, 0, 0] for language in LANGUAGES}
    for package in packages:
        for language in LANGUAGES:
            po = package / "translations" / f"{language}.po"
            if po.exists():
                done, total = counts(po.read_text())
                draft = drafts(po.read_text())
                totals[language][0] += done
                totals[language][1] += draft
                totals[language][2] += total
                rows.append((package.name, language, done, draft, total))
    rows += [("all", language, *numbers) for language, numbers in totals.items()]
    width = max([len(r[0]) for r in rows] + [7])
    print(f"{'':<{width}}         reviewed      drafts")
    for name, language, done, draft, total in rows:
        print(f"{name:<{width}}  {language:<5}  {done:>5}/{total:<5} {100 * done // max(total, 1):>3}%"
              f"  {draft:>5} {100 * draft // max(total, 1):>3}%")


def spec_problems(package):
    """The compiled catalogs that a package's spec does not list: its .qm if
    its catalog has QML's messages, which have a context, its .mo if it has
    its helpers', which have none; a spec that owns all of %{_datadir}/desktop/
    lists them. A login screen theme keeps its .qm in its own folder, which
    its metadata.desktop names (TranslationsDirectory), and SDDM loads it; a
    CMake program compiles its catalogs into itself (qt_add_lrelease)."""
    messages = [m for po in (package / "translations").glob("*.po") for m in entries(po.read_text())]
    if not messages:
        return []
    name = package.name
    if not (package / f"{name}.spec").exists():
        return []
    spec = (package / f"{name}.spec").read_text()
    if any(line.strip() in ("%{_datadir}/desktop/", "%{_datadir}/desktop") for line in spec.splitlines()):
        return []
    wanted = []
    own_place = (any("TranslationsDirectory=" in path.read_text() for path in package.rglob("metadata.desktop"))
                 or any("qt_add_lrelease" in path.read_text() for path in package.rglob("CMakeLists.txt")))
    if any("msgctxt" in m for m in messages) and not own_place:
        wanted.append(f"%{{_datadir}}/desktop/translations/*/{name}.qm")
    if any("msgctxt" not in m for m in messages):
        wanted.append(f"%{{_datadir}}/desktop/locale/*/LC_MESSAGES/{name}.mo")
    return [f"packages/{name}/{name}.spec: %files does not list {w}" for w in wanted if w not in spec]


def check(packages):
    problems = []
    for package in packages:
        for po in sorted((package / "translations").glob("*.po")):
            result = subprocess.run(["msgfmt", "--check", "-o", "/dev/null", po], capture_output=True, text=True)
            if result.returncode:
                problems.append(result.stderr.strip())
        for path in sources(package):
            problems += pragma_problems(path)
        problems += spec_problems(package)
        problems += build_problems(package)
    return problems


def main(argv):
    if not argv or argv[0] not in ("update", "status", "check"):
        sys.exit(__doc__)
    packages = [ROOT / f for f in argv[1:] if (ROOT / f).parent == PACKAGES] if argv[1:] \
        else sorted(p.parent for p in PACKAGES.glob("*/*.spec"))
    if argv[0] == "update":
        for package in packages:
            update(package)
    elif argv[0] == "status":
        status(packages)
    elif problems := check(packages):
        sys.exit("\n".join(problems))
