"""The container image: the boot splash, and how the screen passes from it to
the login screen without a black frame."""

import re
import tomllib

import pytest

pytestmark = pytest.mark.system_image


THEME = "/usr/share/plymouth/themes/shapebit"


@pytest.fixture(scope="module")
def kargs(host, sh):
    return [karg for path in sorted(sh("ls /usr/lib/bootc/kargs.d/*.toml").split())
            for karg in tomllib.loads(host.file(path).content_string).get("kargs", [])]


def test_boot_shows_the_splash_not_messages(kargs):
    assert {"quiet", "splash"} <= set(kargs)


def test_serial_console_does_not_turn_the_splash_into_text(kargs):
    # Plymouth shows boot messages instead of its theme when the kernel
    # console includes a serial port, unless told to ignore it.
    if any(karg.startswith("console=ttyS") for karg in kargs):
        assert "plymouth.ignore-serial-consoles" in kargs


def test_console_background_is_the_splash_color(kargs):
    assert {"vt.default_red=0x1f", "vt.default_grn=0x1a", "vt.default_blu=0x3c"} <= set(kargs)


def test_splash_theme_is_the_default(sh):
    assert sh("plymouth-set-default-theme").strip() == "shapebit"


def test_splash_theme_has_the_logo_and_the_spinner(host):
    for image in ["watermark.png", "throbber-0001.png", "entry.png", "lock.png", "bullet.png"]:
        assert host.file(f"{THEME}/{image}").size > 0, image


def test_initramfs_carries_the_splash(sh):
    files = sh("lsinitrd /usr/lib/modules/*/initramfs.img")
    assert "usr/bin/plymouthd" in files
    assert f"{THEME[1:]}/shapebit.plymouth" in files
    assert f"{THEME[1:]}/watermark.png" in files
    # The spinner's images, which the theme links to (packages/splash/Makefile).
    assert f"{THEME[1:]}/throbber-0001.png" in files
    # And ShapeBit's identity, from the release package.
    assert "ID=shapebit" in sh("lsinitrd -f usr/lib/initrd-release /usr/lib/modules/*/initramfs.img")


def test_login_screen_takes_the_screen_from_the_splash(host):
    # plymouth-quit.service would clear the screen before the greeter draws.
    unit = host.file("/usr/lib/systemd/system/sddm.service.d/10-splash.conf").content_string.splitlines()
    assert "Conflicts=plymouth-quit.service" in unit
    assert "ExecStartPost=-/usr/bin/plymouth quit --retain-splash" in unit


def test_desktop_starts_on_the_splash_color(host):
    compositor = host.file("/usr/share/shapebit/compositor/hyprland.lua").content_string
    assert re.search(r'background_color\s*=\s*"rgb\(1f1a3c\)"', compositor)
    assert 'night = "#1f1a3c"' in host.file("/usr/share/shapebit/themes/palette.toml").content_string
    assert '"background": "#1f1a3c"' in host.file("/usr/share/shapebit/themes/builtin/shapebit-night.json").content_string
    assert "night: glass.background" in host.file("/usr/lib64/qt6/qml/ShapeBit/Greeter/Style.qml").content_string
