"""app-catalog: an app's name, summary, description, and keywords in the
person's language where Flathub's AppStream has them, else in the app's own."""

import importlib.machinery
import importlib.util
import xml.etree.ElementTree as ElementTree

from testkit import package_dir

PROGRAM = package_dir(__file__) / "flatpak" / "app-catalog"
loader = importlib.machinery.SourceFileLoader("app_catalog", str(PROGRAM))
spec = importlib.util.spec_from_loader("app_catalog", loader)
catalog = importlib.util.module_from_spec(spec)
loader.exec_module(catalog)

# As Flathub's collection holds them: each translation whole.
COLLECTION = """<component type="desktop-application">
  <id>org.example.Files</id>
  <name>Files</name>
  <name xml:lang="pl">Pliki</name>
  <name xml:lang="zh-Hans">文件</name>
  <summary>Browse your files</summary>
  <summary xml:lang="pl">Przeglądaj pliki</summary>
  <description><p>Find your files.</p><ul><li>Fast</li></ul></description>
  <description xml:lang="pl"><p>Znajdź swoje pliki.</p><ul><li>Szybko</li></ul></description>
  <keywords><keyword>folder</keyword></keywords>
  <keywords xml:lang="pl"><keyword>katalog</keyword></keywords>
  <keywords xml:lang="de"><keyword>ordner</keyword></keywords>
</component>"""

# As an app's own metadata holds them: each part, then its translations.
METAINFO = """<component type="desktop-application">
  <id>org.example.Notes</id>
  <name>Notes</name>
  <description>
    <p>Write notes.</p>
    <p xml:lang="fr">Écrivez des notes.</p>
    <ul><li>Quick</li><li xml:lang="fr">Rapide</li></ul>
  </description>
  <keywords><keyword>text</keyword><keyword xml:lang="fr">texte</keyword></keywords>
</component>"""


def entry(xml, *names):
    return catalog.entry_of(ElementTree.fromstring(xml), catalog.wanted_languages(names))


def test_the_persons_language_is_tagged_as_appstream_tags_it():
    assert catalog.wanted_languages(["pl_PL.UTF-8"]) == ["pl_PL", "pl"]
    assert catalog.wanted_languages(["zh_CN.UTF-8"]) == ["zh_CN", "zh_Hans", "zh"]
    assert catalog.wanted_languages([]) == []


def test_an_app_reads_in_the_persons_language():
    found = entry(COLLECTION, "pl_PL.UTF-8")
    assert (found["name"], found["summary"]) == ("Pliki", "Przeglądaj pliki")
    assert found["description"] == "Znajdź swoje pliki.\n\n• Szybko"
    assert found["keywords"].split() == ["folder", "katalog", "files"]
    assert entry(COLLECTION, "zh_CN.UTF-8")["name"] == "文件"


def test_what_is_not_translated_stays_in_the_apps_own_language():
    found = entry(COLLECTION, "bg_BG.UTF-8")
    assert (found["name"], found["summary"]) == ("Files", "Browse your files")
    assert found["description"] == "Find your files.\n\n• Fast"
    assert entry(COLLECTION)["keywords"].split() == ["folder", "files"]


def test_translations_beside_each_part_are_chosen_part_by_part():
    assert entry(METAINFO, "fr_FR.UTF-8")["description"] == "Écrivez des notes.\n\n• Rapide"
    assert entry(METAINFO, "fr_FR.UTF-8")["keywords"].split() == ["text", "texte", "notes"]
    assert entry(METAINFO, "pl_PL.UTF-8")["description"] == "Write notes.\n\n• Quick"
