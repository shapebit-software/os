"""translations.py: the packages' catalogs, how much is translated, and what
CI fails on."""

import shutil
import textwrap

import pytest

import translations

PO = textwrap.dedent('''\
    msgid ""
    msgstr ""
    "Language: pl\\n"
    "Plural-Forms: nplurals=3; plural=(n==1 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);\\n"

    #. Settings > Language & Region
    msgctxt "language|"
    msgid "Language"
    msgstr "Język"

    msgctxt "language|"
    msgid "%n file(s)"
    msgid_plural "%n file(s)"
    msgstr[0] "%n plik"
    msgstr[1] "%n pliki"
    msgstr[2] ""

    #, fuzzy
    msgctxt "language|"
    msgid "Formats"
    msgstr "Formaty"

    msgctxt "language|"
    msgid ""
    "A long "
    "string \\"quoted\\""
    msgstr ""

    #~ msgid "Gone"
    #~ msgstr "Nie ma"
    ''')


def test_messages_are_read_with_their_context_plurals_and_continued_lines():
    messages = list(translations.entries(PO))
    assert [m["msgid"] for m in messages] == ["Language", "%n file(s)", "Formats", 'A long string "quoted"']
    assert messages[0]["msgctxt"] == "language|" and messages[0]["msgstr"] == "Język"
    assert messages[1]["msgstr[1]"] == "%n pliki"
    assert messages[2]["fuzzy"]


def test_only_complete_messages_that_are_not_fuzzy_count_as_translated():
    # A plural form missing, fuzzy, and empty are not; the header and what is obsolete do not count.
    assert translations.counts(PO) == (1, 4)


def test_a_fuzzy_message_that_is_filled_in_is_a_draft():
    assert translations.drafts(PO) == 1


def test_a_package_that_leaves_drafts_out_is_refused(tmp_path):
    package = tmp_path / "packages" / "demo"
    package.mkdir(parents=True)
    (package / "Makefile").write_text(
        "\tlrelease-qt6 -silent -nounfinished $$po -qm demo.qm\n"
        "\tmsgfmt -o demo.mo $$po\n"
        "\tmsgfmt --use-fuzzy -o demo.mo $$po\n")
    assert translations.build_problems(package) == [
        "packages/demo/Makefile:1: leaves out the drafts (packages/language/README.md)",
        "packages/demo/Makefile:2: leaves out the drafts (packages/language/README.md)"]


def test_an_extension_with_strings_names_its_installed_file(tmp_path):
    extension = tmp_path / "extension.qml"
    extension.write_text('import QtQuick\nExtension {\n    name: "fonts"\n    label: qsTr("Fonts")\n}\n')
    assert translations.pragma_problems(extension)
    extension.write_text('pragma Translator: "fonts"\n' + extension.read_text())
    assert translations.pragma_problems(extension) == []
    extension.write_text(extension.read_text().replace('Translator: "fonts"', 'Translator: "font"'))
    assert translations.pragma_problems(extension)


def test_an_extension_without_strings_needs_no_pragma(tmp_path):
    extension = tmp_path / "extension.qml"
    extension.write_text('Extension {\n    name: "clock"\n}\n')
    assert translations.pragma_problems(extension) == []


def test_the_descriptions_of_shortcuts_are_read_from_lua(tmp_path):
    (tmp_path / "shortcuts.lua").write_text(textwrap.dedent('''\
        local function bind(keys, description, action) end
        shortcuts.bind(print, "Capture", shortcuts.shell("capture"))
        shortcuts.bind("ALT + " .. print, "Capture window", shortcuts.shell("capture-window"))
        bind("ALT + Tab", "Next window", switch("switch-next"), { repeating = true })
        shortcuts.describe("Super_L", "Assistant: tap to open")
        hl.bind("SUPER + D", shortcuts.shell("dictate-release"), { release = true })
        shortcuts.bind(print, "Capture", shortcuts.shell("again"))
        '''))
    assert translations.descriptions(tmp_path) == ["Capture", "Capture window", "Next window", "Assistant: tap to open"]


def test_sources_leave_out_tests_and_what_is_built(tmp_path):
    for name in ("Main.qml", "logic.js", "tst_logic.qml", "build/Gen.qml", "translations/x.qml", "module/plugin.cpp", "README.md"):
        (tmp_path / name).parent.mkdir(parents=True, exist_ok=True)
        (tmp_path / name).write_text("")
    assert [p.relative_to(tmp_path).as_posix() for p in translations.sources(tmp_path)] == \
        ["Main.qml", "logic.js", "module/plugin.cpp"]


def test_a_library_whose_table_is_marked_for_later_has_strings(tmp_path):
    table = tmp_path / "names.js"
    table.write_text('.pragma library\nvar names = { camera: QT_TRANSLATE_NOOP("names", "Camera") };\n')
    assert translations.marked([table]) == [table]


@pytest.mark.integration
@pytest.mark.skipif(not shutil.which("lupdate-qt6") or not shutil.which("msgfmt"), reason="needs qt6-linguist and gettext")
def test_update_writes_each_languages_catalog_and_keeps_what_is_translated(tmp_path):
    package = tmp_path / "example"
    package.mkdir()
    (package / "Main.qml").write_text('import QtQuick\nItem { property string a: qsTr("Open") }\n')
    (package / "Plain.qml").write_text("import QtQuick\nItem {}\n")
    translations.update(package)
    folder = package / "translations"
    assert sorted(p.name for p in folder.iterdir()) == [f"{l}.po" for l in sorted(translations.LANGUAGES)]  # no en.po
    polish = folder / "pl.po"
    polish.write_text(polish.read_text().replace('msgid "Open"\nmsgstr ""', 'msgid "Open"\nmsgstr "Otwórz"'))
    (package / "Main.qml").write_text('import QtQuick\nItem {\n    property string a: qsTr("Open")\n'
                                      '    function n(x) { return qsTr("%n file(s)", "", x) }\n}\n')
    translations.update(package)
    assert translations.counts(polish.read_text()) == (1, 2)
    assert (folder / "en.po").exists()
    assert translations.check([package]) == []
    # Without the files' lines, which hold the path of this checkout.
    assert not any("#: " in po.read_text() for po in folder.iterdir())
    # A translated plural with a form too few is broken.
    text = polish.read_text().replace('msgstr[0] ""', 'msgstr[0] "%n plik"').replace('msgstr[1] ""', 'msgstr[1] "%n pliki"')
    polish.write_text(text.replace('msgstr[2] ""\n', ""))
    assert translations.check([package])


@pytest.mark.integration
@pytest.mark.skipif(not shutil.which("lupdate-qt6") or not shutil.which("msgmerge"), reason="needs qt6-linguist and gettext")
def test_a_reviewed_translation_whose_english_changed_comes_back_as_a_draft(tmp_path):
    package = tmp_path / "example"
    package.mkdir()
    (package / "Main.qml").write_text('import QtQuick\nItem { property string a: qsTr("Remove the folder") }\n')
    translations.update(package)
    polish = package / "translations" / "pl.po"
    polish.write_text(polish.read_text().replace('msgid "Remove the folder"\nmsgstr ""', 'msgid "Remove the folder"\nmsgstr "Usuń folder"'))
    (package / "Main.qml").write_text('import QtQuick\nItem { property string a: qsTr("Remove this folder") }\n')
    translations.update(package)
    [message] = translations.entries(polish.read_text())
    assert message["msgid"] == "Remove this folder" and message["msgstr"] == "Usuń folder" and message["fuzzy"]
    assert '#| msgid "Remove the folder"' in polish.read_text()
    assert translations.check([package]) == []


@pytest.mark.integration
@pytest.mark.skipif(not shutil.which("lupdate-qt6") or not shutil.which("msgfmt"), reason="needs qt6-linguist and gettext")
def test_each_language_has_its_number_of_plural_forms(tmp_path):
    package = tmp_path / "example"
    package.mkdir()
    (package / "Main.qml").write_text('import QtQuick\nItem { function n(x) { return qsTr("%n file(s)", "", x) } }\n')
    translations.update(package)
    forms = {"zh_CN": 1, "es": 2, "ar": 6, "fr": 2, "ru": 3, "pt_BR": 2, "id": 1, "ja": 1, "ko": 1, "tr": 1, "de": 2, "it": 2,
             "pl": 3, "bg": 2}
    assert set(forms) == set(translations.LANGUAGES)
    for language, count in forms.items():
        [message] = translations.entries((package / "translations" / f"{language}.po").read_text())
        assert sorted(k for k in message if k.startswith("msgstr")) == [f"msgstr[{i}]" for i in range(count)], language
        assert f"nplurals={count};" in translations.PLURALS[language]


def test_a_package_with_no_strings_gets_no_catalogs(tmp_path):
    (tmp_path / "Main.qml").write_text("import QtQuick\nItem {}\n")
    translations.update(tmp_path)
    assert not (tmp_path / "translations").exists()


def test_python_helpers_are_sources_with_or_without_a_suffix(tmp_path):
    (tmp_path / "daemon").write_text("#!/usr/bin/python3\nprint(_('Removed'))\n")
    (tmp_path / "run").write_text("#!/bin/sh\necho _('x')\n")
    (tmp_path / "tables.py").write_text("NAMES = {'a': N_('Camera')}\n")
    (tmp_path / "plain.py").write_text("value = self._('not a mark') + '_'\n")
    (tmp_path / "test_daemon.py").write_text("_('a test')\n")
    found = list(translations.sources(tmp_path))
    assert [p.name for p in found] == ["daemon", "plain.py", "tables.py"]
    assert [p.name for p in translations.marked(found)] == ["daemon", "tables.py"]


@pytest.mark.integration
@pytest.mark.skipif(not shutil.which("lupdate-qt6") or not shutil.which("xgettext"), reason="needs qt6-linguist and gettext")
def test_a_helpers_messages_share_the_catalog_and_keep_their_translations(tmp_path):
    package = tmp_path / "example"
    package.mkdir()
    (package / "Main.qml").write_text('import QtQuick\nItem { property string a: qsTr("Open") }\n')
    (package / "helper").write_text('#!/usr/bin/python3\nprint(_("Remove {name}").format(name="x"))\nprint(N_("Open"))\n')
    translations.update(package)
    polish = package / "translations" / "pl.po"
    text = polish.read_text()
    # The helper's "Open" has no context, the QML's its file's.
    assert 'msgctxt "Main|"\nmsgid "Open"' in text and '\n\nmsgid "Open"' in text
    polish.write_text(text.replace('msgid "Remove {name}"\nmsgstr ""', 'msgid "Remove {name}"\nmsgstr "Usuń {name}"'))
    (package / "Main.qml").write_text('import QtQuick\nItem { property string a: qsTr("Close") }\n')
    translations.update(package)
    text = polish.read_text()
    assert 'msgstr "Usuń {name}"' in text and 'msgid "Close"' in text
    assert translations.counts(text) == (1, 3)
    assert translations.check([package]) == []
    # A Rust helper's tr() too.
    (package / "main.rs").write_text('fn main() { println!("{}", tr("Allow")); }\n')
    translations.update(package)
    assert '\n\nmsgid "Allow"' in polish.read_text()
    (package / "main.rs").unlink()
    # Only Python: a header of its own, and no en.po.
    (package / "Main.qml").unlink()
    translations.update(package)
    assert translations.counts(polish.read_text()) == (1, 2)
    assert "Plural-Forms: nplurals=3" in polish.read_text()
    assert not (package / "translations" / "en.po").exists()


def test_a_spec_lists_the_catalogs_its_package_compiles(tmp_path):
    package = tmp_path / "demo"
    (package / "translations").mkdir(parents=True)
    # A QML message has its file's context; a helper's has none.
    (package / "translations" / "pl.po").write_text('msgctxt "Main|"\nmsgid "Open"\nmsgstr ""\n\nmsgid "Remove"\nmsgstr ""\n')
    (package / "demo.spec").write_text("%files\n%{_datadir}/desktop/shell/demo/\n")
    assert translations.spec_problems(package) == [
        "packages/demo/demo.spec: %files does not list %{_datadir}/desktop/translations/*/demo.qm",
        "packages/demo/demo.spec: %files does not list %{_datadir}/desktop/locale/*/LC_MESSAGES/demo.mo"]
    (package / "demo.spec").write_text("%files\n%{_datadir}/desktop/\n")
    assert translations.spec_problems(package) == []


def test_a_login_screen_theme_keeps_its_catalogs_in_its_own_folder(tmp_path):
    package = tmp_path / "demo"
    (package / "translations").mkdir(parents=True)
    (package / "theme").mkdir()
    (package / "translations" / "pl.po").write_text('msgctxt "Main|"\nmsgid "Open"\nmsgstr ""\n')
    (package / "theme" / "metadata.desktop").write_text("[SddmGreeterTheme]\nTranslationsDirectory=translations\n")
    (package / "demo.spec").write_text("%files\n%{_datadir}/sddm/themes/demo/\n")
    assert translations.spec_problems(package) == []


def test_a_program_that_compiles_its_catalogs_into_itself_lists_none(tmp_path):
    package = tmp_path / "demo"
    (package / "translations").mkdir(parents=True)
    (package / "ui").mkdir()
    (package / "translations" / "pl.po").write_text('msgctxt "Main|"\nmsgid "Open"\nmsgstr ""\n')
    (package / "ui" / "CMakeLists.txt").write_text("qt_add_lrelease(TS_FILES pl.po)\n")
    (package / "demo.spec").write_text("%files\n%{_bindir}/demo\n")
    assert translations.spec_problems(package) == []
