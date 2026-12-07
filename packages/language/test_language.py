"""The image's translations: Qt's own, and no translation tools."""

import pytest

pytestmark = pytest.mark.system_image


def test_qts_own_words_are_translated(host):
    assert host.file("/usr/share/qt6/translations/qtbase_pl.qm").exists


def test_qt_linguist_is_not_installed(host):
    # Only packages' builds and the development image need it: lupdate and
    # lrelease come with the editor, which is an app.
    assert not host.package("qt6-linguist").is_installed
    assert not host.file("/usr/share/applications/qt6-linguist.desktop").exists
