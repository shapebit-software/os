"""The module Translations, built, with catalogs made as the packages make
them: lupdate writes a .po straight from the QML, keeping what is translated;
lrelease compiles it with its drafts, fuzzy entries; English holds only plural
forms. A QML test then reads them through the module, as the shell would."""

import os
import re
import shutil
import subprocess
import textwrap

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

MODULE = package_dir(__file__) / "qml-library" / "ShapeBit" / "Translations"
TOOLS = ("cmake", "lupdate-qt6", "lrelease-qt6", "msgfmt")
RUNNER = shutil.which("qmltestrunner-qt6") or shutil.which("qmltestrunner")

needs_tools = pytest.mark.skipif(not RUNNER or not all(map(shutil.which, TOOLS)),
                                 reason="needs cmake, qt6-linguist, gettext, and qmltestrunner")

FIXTURE = """\
import QtQuick

Item {
    //: A button that opens a file
    readonly property string open: qsTr("Open", "verb")
    readonly property string openState: qsTr("Open", "state")
    readonly property string untranslated: qsTr("Only in English")
    readonly property string fuzzy: qsTr("Fuzzy one")
    property bool on: true
    readonly property var listed: [{ name: qsTr("Open", "verb") }]
    readonly property string chosen: on ? qsTr("Open", "verb") : ""
    function files(n) { return qsTr("%n file(s)", "", n) }
    function folders(n) { return qsTr("%n folder(s)", "", n) }
}
"""

POLISH = {
    ("Fixture|verb", "Open"): "Otwórz",
    ("Fixture|state", "Open"): "Otwarty",
    ("Fixture|", "%n file(s)"): ["%n plik", "%n pliki", "%n plików"],
}

ENGLISH = {
    ("Fixture|", "%n file(s)"): ["%n file", "%n files"],
    ("Fixture|", "%n folder(s)"): ["%n folder", "%n folders"],
}


def entries(po):
    """Each entry of a .po file as (context, source, its lines), header aside."""
    for block in po.split("\n\n")[1:]:
        context = re.search(r'^msgctxt "(.*)"$', block, re.M)
        source = re.search(r'^msgid "(.*)"$', block, re.M)
        yield (context[1] if context else "", source[1]), block


def translate(po, translations, fuzzy=()):
    """What a translator does to a .po: fills in msgstr, and marks some fuzzy."""
    blocks = [po.split("\n\n")[0]]
    for key, block in entries(po):
        if key in translations:
            text = translations[key]
            if isinstance(text, list):
                for index, form in enumerate(text):
                    block = block.replace(f'msgstr[{index}] ""', f'msgstr[{index}] "{form}"')
            else:
                block = block.replace('msgstr ""', f'msgstr "{text}"')
        if key in fuzzy:
            block = block.replace(f'msgctxt "{key[0]}"', f'#, fuzzy\nmsgctxt "{key[0]}"')
            block = block.replace('msgstr ""', 'msgstr "Rozmyty"')
        blocks.append(block)
    return "\n\n".join(blocks)


def run(*command, cwd=None, env=None):
    result = subprocess.run(command, cwd=cwd, env=env, capture_output=True, text=True, check=False)
    assert result.returncode == 0, f"{' '.join(map(str, command))}\n{result.stdout}{result.stderr}"
    return result


@pytest.fixture(scope="module")
def imports(tmp_path_factory):
    """The folder to import ShapeBit.Translations from: the module, built."""
    if not RUNNER or not all(map(shutil.which, TOOLS)):
        pytest.skip("needs cmake, qt6-linguist, gettext, and qmltestrunner")
    build = tmp_path_factory.mktemp("build")
    run("cmake", "-S", MODULE, "-B", build, "-DCMAKE_BUILD_TYPE=RelWithDebInfo")
    run("cmake", "--build", build, "-j", str(os.cpu_count() or 2))
    return build


@pytest.fixture(scope="module")
def catalogs(tmp_path_factory):
    """A package's sources and its catalogs, Polish and English, as it builds them."""
    source = tmp_path_factory.mktemp("package")
    (source / "Fixture.qml").write_text(FIXTURE)
    folder = tmp_path_factory.mktemp("translations")
    polish, english = source / "pl.po", source / "en.po"
    run("lupdate-qt6", "-silent", "Fixture.qml", "-target-language", "pl", "-ts", polish, cwd=source)
    polish.write_text(translate(polish.read_text(), POLISH, fuzzy={("Fixture|", "Fuzzy one")}))
    run("lupdate-qt6", "-silent", "-pluralonly", "Fixture.qml", "-target-language", "en", "-ts", english, cwd=source)
    english.write_text(translate(english.read_text(), ENGLISH))
    for language, po in (("pl", polish), ("en", english)):
        (folder / language).mkdir()
        run("lrelease-qt6", "-silent", po, "-qm", folder / language / "fixture.qm")
    return source, folder


def qml_test(directory, imports, body, env=None):
    test = directory / "tst_case.qml"
    test.write_text("import QtQuick\nimport QtTest\nimport ShapeBit.Translations\n\n" + textwrap.dedent(body))
    # No language chosen in Settings, but where a test says (language.conf).
    environment = {k: v for k, v in os.environ.items() if not k.startswith(("LC_", "LANG"))}
    environment |= {"XDG_CONFIG_HOME": str(directory / "no-settings")} | (env or {})
    run(RUNNER, "-platform", "offscreen", "-import", imports, "-input", test, env=environment)


@needs_tools
def test_lupdate_keeps_qt_contexts_and_the_plural_forms_of_the_language(catalogs):
    source, _ = catalogs
    po = (source / "pl.po").read_text()
    assert 'msgctxt "Fixture|verb"' in po and 'msgctxt "Fixture|state"' in po
    assert "#. A button that opens a file" in po
    assert "nplurals=3;" in po and 'msgstr[2] "%n plików"' in po
    assert "nplurals=2;" in (source / "en.po").read_text()


@needs_tools
def test_lupdate_keeps_the_translations_as_strings_are_added(catalogs, tmp_path):
    source, _ = catalogs
    shutil.copy(source / "pl.po", tmp_path / "pl.po")
    (tmp_path / "Fixture.qml").write_text(FIXTURE.replace("Item {\n", 'Item {\n    readonly property string added: qsTr("Added later")\n', 1))
    run("lupdate-qt6", "-silent", "Fixture.qml", "-target-language", "pl", "-ts", "pl.po", cwd=tmp_path)
    po = (tmp_path / "pl.po").read_text()
    assert 'msgstr "Otwórz"' in po and 'msgid "Added later"' in po
    assert "#, fuzzy" in po


@needs_tools
def test_a_translated_catalog_passes_msgfmt_and_a_broken_one_fails(catalogs, tmp_path):
    source, _ = catalogs
    run("msgfmt", "--check", "-o", os.devnull, source / "pl.po")
    broken = tmp_path / "broken.po"
    broken.write_text((source / "pl.po").read_text().replace('msgstr[2] "%n plików"\n', ""))
    assert subprocess.run(["msgfmt", "--check", "-o", os.devnull, broken], capture_output=True).returncode != 0


@needs_tools
def test_the_shell_reads_the_language_over_english_and_switches_at_once(imports, catalogs):
    source, folder = catalogs
    qml_test(source, imports, f"""\
        TestCase {{
            name: "Translations"
            Fixture {{ id: fixture }}
            Fixture {{
                id: early
                // The catalogs load as another binding is worked out, as the
                // shell's first use of Translations does.
                readonly property string trigger: {{ Translations.folder = "{folder}"; Translations.language = "pl"; return "" }}
            }}

            function initTestCase() {{
                Translations.folder = "{folder}";
                Translations.language = "pl";
            }}
            function test_words_worked_out_before_the_catalogs_loaded_change_too() {{
                compare(early.listed[0].name, "Otwórz", "early listed");
                compare(early.chosen, "Otwórz", "early chosen");
                compare(early.open, "Otwórz", "early open");
            }}
            function test_the_languages_with_catalogs() {{
                compare(Translations.languages, ["en", "pl"]);
            }}
            function test_contexts_tell_the_same_words_apart() {{
                // Words in a list or a condition change too, as the shell's sections do.
                compare(fixture.chosen, "Otwórz", "chosen");
                compare(fixture.listed[0].name, "Otwórz", "listed");
                compare(fixture.open, "Otwórz");
                compare(fixture.openState, "Otwarty");
            }}
            function test_polish_plural_forms() {{
                compare(fixture.files(1), "1 plik");
                compare(fixture.files(2), "2 pliki");
                compare(fixture.files(5), "5 plików");
                compare(fixture.files(12), "12 plików");
                compare(fixture.files(22), "22 pliki");
            }}
            function test_a_draft_shows_until_it_is_reviewed() {{
                compare(fixture.fuzzy, "Rozmyty");
            }}
            function test_what_is_missing_reads_as_english() {{
                compare(fixture.untranslated, "Only in English");
                compare(fixture.folders(1), "1 folder");
                compare(fixture.folders(2), "2 folders");
                compare(fixture.folders(5), "5 folders");
                compare(fixture.folders(12), "12 folders");
                compare(fixture.folders(22), "22 folders");
            }}
            function test_switching_retranslates_at_once() {{
                Translations.language = "en";
                compare(fixture.open, "Open");
                compare(fixture.chosen, "Open", "chosen");
                compare(fixture.listed[0].name, "Open", "listed");
                compare(fixture.files(1), "1 file");
                compare(fixture.files(5), "5 files");
                Translations.language = "pl";
                compare(fixture.open, "Otwórz");
            }}
        }}
        """)


@needs_tools
@pytest.mark.parametrize("env, language", [
    ({"LANG": "pl_PL.UTF-8"}, "pl"),
    ({"LANG": "bg_BG.UTF-8", "LANGUAGE": "pl:en"}, "pl"),
    ({"LANG": "en_GB.UTF-8", "LC_MESSAGES": "pl_PL.UTF-8"}, "pl"),
    ({"LANG": "C", "LANGUAGE": "pl"}, "en"),
    ({"LANG": "de_DE.UTF-8"}, "en"),
], ids=["LANG", "LANGUAGE first", "LC_MESSAGES over LANG", "LANGUAGE ignored under C", "no catalog"])
def test_the_language_at_first_is_the_sessions(imports, catalogs, env, language):
    source, folder = catalogs
    qml_test(source, imports, f"""\
        TestCase {{
            name: "Session"
            function test_language() {{
                Translations.folder = "{folder}";
                compare(Translations.language, "{language}");
            }}
        }}
        """, env)


@needs_tools
def test_the_language_chosen_since_sign_in_comes_first(imports, catalogs, tmp_path):
    # Settings writes it for the next sign-in; the shell, started again before
    # then, is in it at once.
    source, folder = catalogs
    (tmp_path / "environment.d").mkdir()
    (tmp_path / "environment.d" / "language.conf").write_text(
        "# Settings > Language & Region > Language\nLANG=pl_PL.UTF-8\nLC_MESSAGES=pl_PL.UTF-8\nLANGUAGE=pl_PL:pl:en\n")
    qml_test(source, imports, f"""\
        TestCase {{
            name: "Chosen"
            function test_language() {{
                Translations.folder = "{folder}";
                compare(Translations.language, "pl");
            }}
        }}
        """, {"LANG": "en_US.UTF-8", "XDG_CONFIG_HOME": str(tmp_path)})


@needs_tools
def test_a_language_conf_with_no_language_is_not_the_one_of_sign_in(imports, catalogs, tmp_path):
    # The person went back to the system's language: not the session's, which
    # was theirs at sign-in.
    source, folder = catalogs
    (tmp_path / "environment.d").mkdir()
    (tmp_path / "environment.d" / "language.conf").write_text("# Settings > Language & Region > Language\n")
    qml_test(source, imports, f"""\
        TestCase {{
            name: "System"
            function test_language() {{
                Translations.folder = "{folder}";
                verify(Translations.language !== "pl");
            }}
        }}
        """, {"LANG": "pl_PL.UTF-8", "XDG_CONFIG_HOME": str(tmp_path)})


@needs_tools
def test_a_language_written_right_to_left_mirrors_every_window(imports, catalogs, tmp_path):
    source, folder = catalogs
    arabic = tmp_path / "translations"
    shutil.copytree(folder, arabic)
    shutil.copytree(arabic / "pl", arabic / "ar")
    qml_test(source, imports, f"""\
        import QtQuick.Window

        TestCase {{
            name: "RightToLeft"
            when: windowShown

            Component {{
                id: window
                Window {{
                    property alias row: row
                    width: 100
                    height: 20
                    Row {{
                        id: row
                        anchors.fill: parent
                        Item {{ width: 10; height: 10 }}
                    }}
                }}
            }}

            function test_arabic_mirrors_shown_windows_and_new_ones() {{
                Translations.folder = "{arabic}";
                Translations.language = "en";
                const before = createTemporaryObject(window, this, {{ visible: true }});
                compare(Translations.rightToLeft, false);
                compare(before.row.children[0].x, 0);
                Translations.language = "ar";
                verify(Translations.rightToLeft);
                compare(Qt.application.layoutDirection, Qt.RightToLeft);
                tryCompare(before.row.children[0], "x", 90);
                const after = createTemporaryObject(window, this, {{ visible: true }});
                tryCompare(after.row.children[0], "x", 90);
                Translations.language = "en";
                tryCompare(before.row.children[0], "x", 0);
                compare(Qt.application.layoutDirection, Qt.LeftToRight);
            }}
        }}
        """)


RELOAD = r"""
#include <QGuiApplication>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QTimer>
#include <cstdio>

// A generation of the shell: an engine of its own, with Translations.
static QObject *generation(QQmlEngine &engine, const QByteArray &body)
{
    engine.addImportPath(qEnvironmentVariable("IMPORTS"));
    QQmlComponent component(&engine);
    component.setData("import QtQuick\nimport QtQuick.Window\nimport ShapeBit.Translations\n" + body, QUrl());
    QObject *object = component.create();
    if (!object)
        qFatal("%s", qPrintable(component.errorString()));
    return object;
}

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    const QByteArray folder = qgetenv("FOLDER");
    QQmlEngine old;
    generation(old, "QtObject { Component.onCompleted: { Translations.folder = '" + folder
        + "'; Translations.language = 'ar' } }");
    // The next generation, in English, starts while the old one lives.
    QQmlEngine next;
    QObject *now = generation(next, "Window { visible: true; width: 10; height: 10\n"
        " Component.onCompleted: Translations.folder = '" + folder + "'\n"
        " function words() { return qsTranslate('Fixture', 'Open', 'verb') }\n"
        " function mirrored() { return contentItem.LayoutMirroring.enabled } }");
    QTimer::singleShot(200, [&] {
        QVariant words, mirrored;
        QMetaObject::invokeMethod(now, "words", Q_RETURN_ARG(QVariant, words));
        QMetaObject::invokeMethod(now, "mirrored", Q_RETURN_ARG(QVariant, mirrored));
        std::printf("%s %d %d\n", qPrintable(words.toString()), mirrored.toBool(),
                    app.layoutDirection() == Qt::RightToLeft);
        app.quit();
    });
    return app.exec();
}
"""


@needs_tools
def test_a_reload_is_in_the_new_language_alone(imports, catalogs, tmp_path):
    """A regression: after a reload from Arabic to English, the old engine's
    Translations, alive while the new one starts, kept its catalogs installed
    and mirrored the new windows."""
    source, folder = catalogs
    arabic = tmp_path / "translations"
    shutil.copytree(folder, arabic)
    shutil.copytree(arabic / "pl", arabic / "ar")
    program = tmp_path / "reload"
    program.mkdir()
    (program / "main.cpp").write_text(RELOAD)
    (program / "CMakeLists.txt").write_text(
        "cmake_minimum_required(VERSION 3.21)\nproject(reload LANGUAGES CXX)\n"
        "find_package(Qt6 REQUIRED COMPONENTS Quick)\nadd_executable(reload main.cpp)\n"
        "target_link_libraries(reload PRIVATE Qt6::Quick)\n")
    run("cmake", "-S", program, "-B", program / "build")
    run("cmake", "--build", program / "build")
    environment = {k: v for k, v in os.environ.items() if not k.startswith(("LC_", "LANG"))}
    environment |= {"IMPORTS": str(imports), "FOLDER": str(arabic), "QT_QPA_PLATFORM": "offscreen",
                    "XDG_CONFIG_HOME": str(tmp_path / "no-settings")}
    result = run(program / "build" / "reload", env=environment)
    assert result.stdout.split() == ["Open", "0", "0"]
