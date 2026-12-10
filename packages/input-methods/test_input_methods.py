"""The image: Fcitx5 starts with the session and by D-Bus, with pinyin, Mozc,
and Hangul;
applications are told to use it; its own switching keys are off, and so is
cloud pinyin."""

import pytest

pytestmark = pytest.mark.system_image

UNITS = "/usr/lib/systemd/user"


def test_fcitx5_and_its_input_methods_are_there(host):
    assert host.exists("fcitx5")
    for method in ["pinyin", "mozc", "hangul"]:
        assert host.file(f"/usr/share/fcitx5/addon/{method}.conf").is_file, method


def test_it_starts_with_the_session_and_by_d_bus(host):
    assert host.file(f"{UNITS}/shapebit-input-methods.service").is_file
    assert host.file(f"{UNITS}/graphical-session.target.wants/shapebit-input-methods.service").is_symlink
    alias = host.file(f"{UNITS}/dbus-org.fcitx.Fcitx5.service")
    assert alias.is_symlink and alias.linked_to == f"{UNITS}/shapebit-input-methods.service"


def test_applications_are_told_to_use_it(host):
    environment = host.file("/usr/lib/environment.d/60-input-methods.conf").content_string
    assert 'QT_IM_MODULES="wayland;fcitx"' in environment
    assert "XMODIFIERS=@im=fcitx" in environment
    # GTK uses Wayland's text input; Fedora's autostart would set GTK_IM_MODULE.
    assert not any(line.startswith("GTK_IM_MODULE=") for line in environment.splitlines())
    assert not host.file("/etc/xdg/autostart/org.fcitx.Fcitx5.desktop").exists


def test_its_keys_are_off_and_nothing_typed_leaves(host):
    config = host.file("/usr/share/shapebit/input-methods/fcitx5/config").content_string
    assert "[Hotkey/TriggerKeys]\n\n" in config
    assert "[Hotkey/EnumerateGroupForwardKeys]\n\n" in config
    assert "0=cloudpinyin" in config
