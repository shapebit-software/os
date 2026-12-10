"""The image's fonts: each role's chain, IBM Plex wherever it has the script,
then Noto, then emoji (configuration/52-desktop-fonts.conf), as fontconfig orders them."""

import pytest

pytestmark = pytest.mark.system_image


def chain(sh, pattern):
    """The families fontconfig falls back through for a pattern, in order."""
    return sh("fc-match -s -f '%%{family[0]}\\n' %s", pattern).splitlines()


SANS = ["IBM Plex Sans", "IBM Plex Sans Arabic", "IBM Plex Sans SC", "IBM Plex Sans JP", "IBM Plex Sans KR", "Noto Sans"]


@pytest.mark.parametrize("role, families", [
    ("system\\-ui", SANS),
    ("sans-serif", SANS),
    ("serif", ["IBM Plex Serif", "Noto Naskh Arabic", "Noto Serif CJK SC", "Noto Serif"]),
    ("monospace", ["IBM Plex Mono", "Noto Sans Mono CJK SC", "IBM Plex Sans Arabic", "Noto Sans Mono"]),
])
def test_each_role_is_its_chain_then_emoji(sh, role, families):
    found = chain(sh, role)
    assert found[0] == families[0]
    positions = [found.index(family) for family in families + ["Noto Color Emoji"]]
    assert positions == sorted(positions), found


@pytest.mark.parametrize("role, arabic, chinese", [
    ("system\\-ui", "IBM Plex Sans Arabic", "IBM Plex Sans SC"),
    ("serif", "Noto Naskh Arabic", "Noto Serif CJK SC"),
    ("monospace", "IBM Plex Sans Arabic", "Noto Sans Mono CJK SC"),
])
def test_arabic_and_chinese_show_in_each_role(sh, role, arabic, chinese):
    # ب (U+0628) and 中 (U+4E2D).
    assert sh("fc-match -f '%%{family[0]}' %s", f"{role}:charset=628").strip() == arabic
    assert sh("fc-match -f '%%{family[0]}' %s", f"{role}:charset=4e2d").strip() == chinese


@pytest.mark.parametrize("pattern, family", [
    # 中 (U+4E2D) in Japanese and Korean text, and 가 (U+AC00).
    ("system\\-ui:lang=ja:charset=4e2d", "IBM Plex Sans JP"),
    ("serif:lang=ja:charset=4e2d", "Noto Serif CJK JP"),
    ("monospace:lang=ja:charset=4e2d", "Noto Sans Mono CJK JP"),
    ("system\\-ui:lang=ko:charset=ac00", "IBM Plex Sans KR"),
    ("serif:lang=ko:charset=ac00", "Noto Serif CJK KR"),
    ("system\\-ui:charset=ac00", "IBM Plex Sans KR"),
    # Their Latin stays IBM Plex's.
    ("system\\-ui:lang=ja", "IBM Plex Sans"),
])
def test_japanese_and_korean_text_takes_its_own_fonts(sh, pattern, family):
    assert sh("fc-match -f '%%{family[0]}' %s", pattern).strip() == family


def test_what_plex_lacks_comes_from_noto(sh):
    # Polytonic Greek (U+1FB6), which IBM Plex Sans lacks.
    assert sh("fc-match -f '%{family[0]}' 'sans-serif:charset=1fb6'").strip() == "Noto Sans"


def test_a_persons_choice_comes_first(sh):
    # As Settings writes it: strong, before the role, in 50-user.conf's file.
    rule = ('<fontconfig><alias binding="same"><family>system-ui</family>'
            '<prefer><family>Noto Serif</family></prefer></alias></fontconfig>')
    script = ('export HOME=$(mktemp -d) && mkdir -p $HOME/.config/fontconfig && printf %s "$1" >$HOME/.config/fontconfig/fonts.conf'
              " && fc-match -f '%{family[0]}' 'system\\-ui'; rm -r $HOME")
    assert sh("sh -c %s sh %s", script, rule) == "Noto Serif"


def test_cantarell_does_not_take_system_ui(sh):
    assert "Cantarell" not in sh("fc-list : family")


def test_instrument_sans_is_gone(sh):
    assert "Instrument Sans" not in sh("fc-list : family")


@pytest.mark.parametrize("key, value", [
    ("font-name", "'system-ui 11'"),
    ("document-font-name", "'sans-serif 11'"),
    ("monospace-font-name", "'monospace 11'"),
])
def test_gtk_names_the_roles(sh, key, value):
    # So that GTK follows the rules, the person's choice first.
    assert sh("gsettings get org.gnome.desktop.interface %s 2>/dev/null", key).strip() == value
