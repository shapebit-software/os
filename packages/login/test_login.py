"""The container image: the login screen."""

import pytest

pytestmark = pytest.mark.system_image


def login_conf(host):
    return host.file("/usr/lib/sddm/sddm.conf.d/10-login.conf").content_string.splitlines()


def test_login_screen_uses_the_login_theme(host):
    assert "Current=shapebit" in login_conf(host)
    assert host.file("/usr/share/sddm/themes/shapebit/Main.qml").size > 0


def test_login_screen_lists_homed_users(host):
    assert "MaximumUid=60513" in login_conf(host)


def test_login_themes_font_is_the_interface_font(sh):
    assert sh("fc-match -f '%{family[0]}' 'system\\-ui'").strip() == "IBM Plex Sans"


def test_desktop_session_is_installed(host):
    assert "TryExec=uwsm" in host.file("/usr/share/wayland-sessions/shapebit.desktop").content_string


def test_login_screen_offers_only_the_desktop_session(sh):
    assert sh("ls -A /usr/share/wayland-sessions").split() == ["shapebit.desktop"]
    assert sh("ls -A /usr/share/xsessions 2>/dev/null || true").split() == []


def test_login_screen_shows_the_selected_persons_wallpaper(host):
    # The module Wallpaper, which Qt finds in its own folder of QML modules,
    # draws it and reads the person's choice, which needs XMLHttpRequest to
    # read files.
    assert "Choice 1.0 Choice.qml" in host.file("/usr/lib64/qt6/qml/ShapeBit/Wallpaper/qmldir").content_string
    assert host.file("/usr/share/shapebit/backgrounds/four-seasons/europe-winter-day.jpg").is_file
    assert "import ShapeBit.Wallpaper" in host.file("/usr/share/sddm/themes/shapebit/Main.qml").content_string
    assert "GreeterEnvironment=QML_XHR_ALLOW_FILE_READ=1" in login_conf(host)


def test_each_person_has_a_wallpaper_folder_at_sign_in(host):
    # /var is the machine's: systemd-tmpfiles makes the folder at boot.
    assert "d /var/lib/shapebit/wallpaper 0755 root root" in host.file("/usr/lib/tmpfiles.d/shapebit-wallpaper.conf").content_string
    dropin = host.file("/usr/lib/systemd/system/user-runtime-dir@.service.d/wallpaper.conf")
    assert "/usr/libexec/shapebit/wallpaper-folder %i" in dropin.content_string


def test_login_screen_runs_in_hyprland(host):
    # Weston, SDDM's usual compositor, shows the greeter without a cursor.
    assert "CompositorCommand=start-hyprland -- --config /usr/lib/sddm/compositor.lua" in login_conf(host)


def test_login_screens_compositor_configuration_is_valid(sh):
    # Hyprland refuses to run as root and needs a runtime directory even to
    # verify its configuration.
    sh(
        "setpriv --reuid=nobody --regid=nobody --clear-groups sh -c "
        "'XDG_RUNTIME_DIR=$(mktemp -d) exec Hyprland --verify-config "
        "--config /usr/lib/sddm/compositor.lua'"
    )
