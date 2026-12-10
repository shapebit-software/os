import importlib.util
import shutil
import subprocess

import pytest

from testkit import package_dir

# Installed as shapebit.translations; here, by its file.
spec = importlib.util.spec_from_file_location("translations", package_dir(__file__) / "helpers/translations.py")
translations = importlib.util.module_from_spec(spec)
spec.loader.exec_module(translations)
Translator, languages = translations.Translator, translations.languages

CATALOG = """\
msgid ""
msgstr ""
"Content-Type: text/plain; charset=UTF-8\\n"
"Plural-Forms: nplurals=3; plural=(n==1 ? 0 : n%10>=2 && n%10<=4 && (n%100<10 || n%100>=20) ? 1 : 2);\\n"

msgid "Remove {name}"
msgstr "Usuń {name}"

msgid "{n} file"
msgid_plural "{n} files"
msgstr[0] "{n} plik"
msgstr[1] "{n} pliki"
msgstr[2] "{n} plików"
"""


def settings(tmp_path, text):
    (tmp_path / "environment.d").mkdir(parents=True, exist_ok=True)
    (tmp_path / "environment.d" / "language.conf").write_text(text)


def test_the_environments_languages_come_first_and_stop_at_english(tmp_path):
    home = {"XDG_CONFIG_HOME": str(tmp_path)}
    assert languages({**home, "LANG": "bg_BG.UTF-8", "LANGUAGE": "bg_BG:bg:en:pl"}) == ["bg_BG", "bg"]
    assert languages({**home, "LANG": "en_US.UTF-8", "LANGUAGE": "pl"}) == ["pl"]
    assert languages({**home, "LANG": "en_US.UTF-8"}) == []
    assert languages({**home, "LANG": "pl_PL.UTF-8"}) == ["pl_PL.UTF-8"]


def test_the_c_locale_is_english_whatever_language_says(tmp_path):
    assert languages({"XDG_CONFIG_HOME": str(tmp_path), "LANG": "C.UTF-8", "LANGUAGE": "pl"}) == []
    assert languages({"XDG_CONFIG_HOME": str(tmp_path), "LC_ALL": "C", "LANG": "pl_PL.UTF-8"}) == []


def test_settings_choice_wins_over_the_environment_of_sign_in(tmp_path, monkeypatch):
    settings(tmp_path, "# Settings > Language & Region\nLANG=pl_PL.UTF-8\nLC_MESSAGES=pl_PL.UTF-8\nLANGUAGE=pl_PL:pl:en\n")
    assert languages({"XDG_CONFIG_HOME": str(tmp_path), "LANG": "bg_BG.UTF-8", "LANGUAGE": "bg:en"}) == ["pl_PL", "pl"]
    # Only the comment: the system's language, not the one of sign-in.
    system = tmp_path / "locale.conf"
    monkeypatch.setattr(translations, "SYSTEM", system)
    settings(tmp_path, "# Settings > Language & Region\n")
    system.write_text('LANG="fr_FR.UTF-8"\n')
    assert languages({"XDG_CONFIG_HOME": str(tmp_path), "LANG": "bg_BG.UTF-8", "LANGUAGE": "bg:en"}) == ["fr_FR.UTF-8"]
    system.unlink()
    assert languages({"XDG_CONFIG_HOME": str(tmp_path), "LANG": "bg_BG.UTF-8", "LANGUAGE": "bg:en"}) == []


@pytest.mark.integration
@pytest.mark.skipif(not shutil.which("msgfmt"), reason="needs gettext")
def test_a_helper_follows_the_language_chosen_while_it_runs(tmp_path):
    folder = tmp_path / "locale" / "pl" / "LC_MESSAGES"
    folder.mkdir(parents=True)
    (tmp_path / "pl.po").write_text(CATALOG)
    subprocess.run(["msgfmt", "-o", folder / "shapebit-demo.mo", tmp_path / "pl.po"], check=True)
    config = tmp_path / "config"
    translator = Translator("demo", tmp_path / "locale", {"XDG_CONFIG_HOME": str(config), "LANG": "en_US.UTF-8"})
    assert translator.gettext("Remove {name}") == "Remove {name}"
    settings(config, "LANG=pl_PL.UTF-8\nLC_MESSAGES=pl_PL.UTF-8\nLANGUAGE=pl_PL:pl:en\n")
    assert translator.gettext("Remove {name}").format(name="Firefox") == "Usuń Firefox"
    assert [translator.ngettext("{n} file", "{n} files", n).format(n=n) for n in (1, 3, 5)] == ["1 plik", "3 pliki", "5 plików"]
    # Untranslated: English.
    assert translator.gettext("Cancel") == "Cancel"
