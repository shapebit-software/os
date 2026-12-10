"""The installed system: the compositor's plugin is there, built for the
Hyprland the system has, so that it loads; the screen reader can speak; and
the compositor and Settings find what they load."""

import pytest

pytestmark = pytest.mark.system_installed


def test_the_plugin_is_built_for_the_installed_hyprland(host, sh):
    assert host.file("/usr/lib64/shapebit/accessibility.so").is_file
    hyprland = sh("rpm -q --qf '%{VERSION}-%{RELEASE}' hyprland").strip()
    assert f"hyprland = {hyprland}" in sh("rpm -q --requires shapebit-accessibility")


def test_the_screen_reader_and_its_voice_are_there(host):
    for command in ("orca", "speech-dispatcher", "espeak-ng", "wlrctl", "wtype"):
        assert host.exists(command), command
    assert host.file("/usr/lib64/speech-dispatcher-modules/sd_espeak-ng").is_file
    assert host.file("/usr/lib/systemd/user/shapebit-screen-reader.service").is_file


@pytest.mark.parametrize("path", [
    "/usr/share/shapebit/compositor/shortcuts.d/accessibility.lua",
    "/usr/share/shapebit/accessibility/login.lua",
    "/usr/share/shapebit/accessibility/filters/grayscale.frag",
    "/usr/share/shapebit/accessibility/filters/deuteranopia.frag",
    "/usr/share/shapebit/shell/extensions/accessibility.qml",
    "/usr/share/shapebit/shell/accessibility/defaults.json",
])
def test_what_the_compositor_and_the_shell_load_is_installed(host, path):
    assert host.file(path).is_file


def test_mono_audio_is_a_setting_of_wireplumber(sh):
    assert "node.features.audio.mono" in sh("cat /usr/share/wireplumber/wireplumber.conf")


def test_the_login_screen_runs_the_plugin(host, wait_until):
    # The login screen's compositor loads it (compositor/login.lua) and answers as the
    # greeter's user, once it has started after the boot.
    def plugins():
        runtime = host.run("ls -d /run/user/$(id -u sddm)").stdout.strip()
        signature = host.run(f"ls {runtime}/hypr 2>/dev/null | head -1").stdout.strip()
        return host.run(f"runuser -u sddm -- env XDG_RUNTIME_DIR={runtime} HYPRLAND_INSTANCE_SIGNATURE={signature} "
                        "hyprctl plugin list").stdout

    listed = wait_until(lambda: "keyboard monitor" in plugins() and plugins(), timeout=60)
    assert listed and "A keyboard monitor for screen readers" in listed, plugins()
