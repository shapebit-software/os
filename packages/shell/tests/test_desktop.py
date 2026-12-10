"""The container image: the desktop session, its portals, and its applications."""

import ast
import json

import pytest

pytestmark = pytest.mark.system_image


PORTALS = "/usr/share/xdg-desktop-portal/shapebit-portals.conf"
PORTAL_DIR = "/usr/share/xdg-desktop-portal/portals"


@pytest.mark.parametrize(
    "command",
    [
        "start-hyprland", "hyprland-dialog", "qs", "grim", "slurp", "wf-recorder", "xdg-user-dir", "wl-copy", "wl-paste",
        "pipewire", "wireplumber", "pipewire-pulse", "upower", "hypridle", "brightnessctl", "clipman",
        "secret-tool", "flatpak", "distrobox", "pw-record", "pw-play", "wtype", "setpriv", "ffmpeg", "ffprobe",
    ],
)  # fmt: skip
def test_desktop_command_is_installed(host, command):
    assert host.exists(command)


@pytest.mark.parametrize(
    "path",
    [
        "/usr/libexec/shapebit/share-picker",
        "/usr/libexec/shapebit/app",
        "/usr/libexec/shapebit/app-catalog",
        "/usr/libexec/shapebit/downloads",
        "/usr/libexec/shapebit/camera",
        "/usr/libexec/shapebit/skip-silence",
    ],
)
def test_desktop_helper_is_python(host, path):
    helper = host.file(path)
    assert helper.mode & 0o111
    ast.parse(helper.content_string)


# The helpers in Rust (their packages' Cargo.toml).
@pytest.mark.parametrize("path", ["/usr/libexec/shapebit/connection-agent", "/usr/libexec/shapebit/portal",
                                  "/usr/libexec/shapebit/microphone-level"])
def test_desktop_helper_is_a_program(host, path):
    helper = host.file(path)
    assert helper.mode & 0o111
    assert helper.content[:4] == b"\x7fELF"


@pytest.mark.parametrize(
    "path",
    [
        "/usr/share/shapebit/shell/shell.qml",
        "/usr/share/shapebit/shell/defaults.json",
        "/usr/lib/systemd/user/shapebit-clipboard.service",
        f"{PORTAL_DIR}/hyprland.portal",
        f"{PORTAL_DIR}/oo7-portal.portal",
        "/usr/libexec/oo7-daemon",
        "/usr/share/applications/org.gnome.Nautilus.desktop",
        "/usr/share/applications/org.gnome.Ptyxis.desktop",
        "/usr/share/polkit-1/rules.d/50-os-update.rules",
        "/usr/share/thumbnailers/glycin-image-rs.thumbnailer",
        "/usr/share/thumbnailers/gst-video-thumbnailer.thumbnailer",
    ],
)
def test_desktop_file_is_installed(host, path):
    assert host.file(path).size > 0


def test_apps_shows_no_session_tools(host):
    # UWSM's unit manager is for the session, not for people; the command stays.
    assert not host.file("/usr/share/applications/uuctl.desktop").exists
    assert host.file("/usr/bin/uuctl").exists


@pytest.mark.parametrize("helper", ["dictate", "hear"])
def test_dictation_helpers_are_installed(host, helper):
    assert host.file(f"/usr/libexec/shapebit/{helper}").mode & 0o111


def test_the_assistant_has_its_sound_when_it_hears_a_request(host):
    # assistant/shell-extension/Assistant.qml plays it with pw-play.
    assert host.file("/usr/share/sounds/freedesktop/stereo/message.oga").size > 0
    assert host.exists("pw-play")


def test_speech_has_its_runtime_but_no_speech_model(sh, host):
    # The engine gets as far as loading Parakeet only with its libraries in
    # place. Speech models are extras, downloaded when the person chooses.
    assert host.file("/usr/libexec/shapebit/speech-engine").mode & 0o111
    assert "not found" not in sh("ldd /usr/libexec/shapebit/speech-engine")
    for path in ("/usr/share/parakeet", "/usr/share/whisper", "/usr/bin/whisper-cli", "/usr/lib64/dictation"):
        assert not host.file(path).exists


def test_sherpa_is_shapebits_build_on_fedoras_onnx_runtime(sh, host):
    # packages/speech/sherpa-onnx: one ONNX Runtime in the image, Fedora's, and the bundled
    # libraries' licenses with the package.
    libraries = sh("ldd /usr/libexec/shapebit/speech-engine")
    for library, package in (("libsherpa-onnx-c-api.so", "sherpa-onnx"), ("libonnxruntime.so", "onnxruntime")):
        path = next(line.split()[2] for line in libraries.splitlines() if library in line)
        assert sh("rpm -qf --qf '%%{NAME}' %s", path) == package
    package = sh("rpm -ql sherpa-onnx").split()
    assert not [f for f in package if "/libonnxruntime" in f]
    assert host.file("/usr/share/licenses/sherpa-onnx/LICENSE").is_file
    for library in ("kaldi-native-fbank", "kissfft", "utf8proc", "openfst", "hclust-cpp", "eigen"):
        assert host.file(f"/usr/share/licenses/sherpa-onnx/{library}").is_directory, library
    # And it declares them, for the SBOM.
    assert "bundled(kissfft)" in sh("rpm -q --provides sherpa-onnx")


def test_extras_can_be_downloaded_by_administrators(host, sh):
    assert host.file("/usr/libexec/shapebit/extra").mode & 0o111
    assert "d /var/lib/shapebit/extras 2775 root wheel" in host.file("/usr/lib/tmpfiles.d/shapebit-extras.conf").content_string
    catalog = json.loads(sh("EXTRAS_DIR=/tmp /usr/libexec/shapebit/extra list"))
    assert "parakeet" in [extra["id"] for extra in catalog["extras"]]


def test_assistant_is_installed_and_starts_with_its_socket(host, sh):
    assert host.file("/usr/libexec/shapebit/assistant").mode & 0o111
    # Built without the online providers' feature: it registers none.
    sh("python3 -c 'assert b\"ASSISTANT_TEST_PROVIDERS\" not in open(\"/usr/libexec/shapebit/assistant\", \"rb\").read()'")
    assert host.file("/usr/share/shapebit/assistant/skills/writing.md").content_string.startswith("---\nname: writing\n")
    units = "/usr/lib/systemd/user"
    for unit in ("shapebit-assistant.socket", "shapebit-assistant.service", "shapebit-language-model@.socket", "shapebit-language-model@.service",
                 "shapebit-language-model-ready@.service", "shapebit-llama-server@.service"):
        assert host.file(f"{units}/{unit}").size > 0
    assert host.file(f"{units}/sockets.target.wants/shapebit-assistant.socket").linked_to == f"{units}/shapebit-assistant.socket"


def test_speech_model_starts_with_its_socket(host):
    units = "/usr/lib/systemd/user"
    for unit in ("shapebit-speech-model.socket", "shapebit-speech-model.service"):
        assert host.file(f"{units}/{unit}").size > 0
    assert host.file(f"{units}/sockets.target.wants/shapebit-speech-model.socket").linked_to == f"{units}/shapebit-speech-model.socket"
    assert "speech-engine --serve" in host.file(f"{units}/shapebit-speech-model.service").content_string


def test_assistant_model_is_an_extra_not_in_the_image(host, sh):
    models = json.loads(host.file("/usr/share/shapebit/assistant/models.json").content_string)
    local = [m["extra"] for m in models if m["where"] == "local"]
    catalog = json.loads(sh("EXTRAS_DIR=/tmp /usr/libexec/shapebit/extra list"))
    assert "gemma-4-e2b" in local and set(local) <= {extra["id"] for extra in catalog["extras"]}
    assert not host.file("/var/lib/shapebit/extras/gemma-4-e2b").exists


def test_llama_server_is_shapebits_package_with_its_own_libraries(sh, host):
    # packages/assistant/third-party/llama-server: every file is the package's, its libraries stay
    # private, and its notices come with it.
    assert "version: " in sh("/usr/libexec/llama/llama-server --version 2>&1")
    assert "not found" not in sh("ldd /usr/libexec/llama/llama-server")
    assert host.file("/usr/libexec/llama/libggml-cpu-haswell.so").size > 0
    assert sh("rpm -qf --qf '%{NAME}\\n' /usr/libexec/llama/llama-server /usr/libexec/llama/libggml-cpu-haswell.so").split() == [
        "llama-server", "llama-server"]
    assert "libggml" not in sh("rpm -q --provides llama-server")
    for notice in ("LICENSE", "LICENSE-jsonhpp", "LICENSE-cpp-httplib", "LICENSE-xxhash"):
        assert host.file(f"/usr/share/licenses/llama-server/{notice}").size > 0
    assert "Copyright 2024 Mozilla Foundation" in host.file("/usr/share/licenses/llama-server/LICENSE-llamafile").content_string


def test_compositor_configuration_is_valid(sh):
    # Hyprland refuses to run as root and needs a runtime directory even to
    # verify its configuration.
    sh(
        "setpriv --reuid=nobody --regid=nobody --clear-groups sh -c "
        "'XDG_RUNTIME_DIR=$(mktemp -d) exec Hyprland --verify-config "
        "--config /usr/share/shapebit/compositor/hyprland.lua'"
    )


def test_compositor_shows_no_donation_or_news_windows(host):
    compositor = host.file("/usr/share/shapebit/compositor/hyprland.lua").content_string
    assert "no_update_news = true" in compositor and "no_donation_nag = true" in compositor


def test_compositor_does_not_move_the_pointer_to_focused_windows(host):
    compositor = host.file("/usr/share/shapebit/compositor/hyprland.lua").content_string
    assert "cursor = { no_warps = true }" in compositor


def test_python_scripts_find_gobject(sh):
    sh("""python3 -c 'import gi; gi.require_version("Gio", "2.0"); from gi.repository import Gio, GLib'""")


def test_portals_are_hyprlands_and_oo7s(host):
    lines = host.file(PORTALS).content_string.splitlines()
    assert "default=hyprland" in lines
    assert "org.freedesktop.impl.portal.Secret=oo7-portal" in lines


def test_only_oo7_offers_the_secret_service(host):
    # Two providers would race for org.freedesktop.secrets.
    assert not host.package("gnome-keyring").is_installed


@pytest.mark.parametrize(
    "interface",
    ["FileChooser", "Screenshot", "AppChooser", "Access", "Account", "Background",
     "DynamicLauncher", "Inhibit", "Notification", "Settings", "Wallpaper"],
)  # fmt: skip
def test_other_portals_are_the_shells(host, interface):
    name = f"org.freedesktop.impl.portal.{interface}"
    assert f"{name}=shell" in host.file(PORTALS).content_string.splitlines()
    assert name in host.file(f"{PORTAL_DIR}/shell.portal").content_string


def test_dbus_starts_the_shells_portal(host):
    service = "/usr/share/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service"
    assert "Exec=/usr/libexec/shapebit/portal" in host.file(service).content_string.splitlines()


def test_sharing_the_screen_asks_through_the_shell(host, sh):
    # Hyprland's portal reads its configuration from XDG_CONFIG_HOME/hypr only.
    xdph = host.file("/usr/share/shapebit/portal/hypr/xdph.conf").content_string
    assert "custom_picker_binary = /usr/libexec/shapebit/share-picker" in xdph
    unit = sh("systemctl --user --global cat xdg-desktop-portal-hyprland.service")
    assert "Environment=XDG_CONFIG_HOME=/usr/share/shapebit/portal" in unit.splitlines()


def test_distrobox_starts_from_this_fedoras_toolbox_image(host, sh):
    fedora = sh("rpm -E %fedora").strip()
    expected = f'container_image_default="registry.fedoraproject.org/fedora-toolbox:{fedora}"'
    assert expected in host.file("/usr/share/distrobox/distrobox.conf").content_string.splitlines()


def test_flathub_is_a_system_remote(sh):
    # Flatpak adds the remotes in /usr/share/flatpak/remotes.d by itself.
    remotes = sh("flatpak remotes --system --columns=name,url").split()
    assert remotes[:2] == ["flathub", "https://dl.flathub.org/repo/"]


def test_image_viewer_opens_tiff(host):
    mimeapps = host.file("/usr/share/applications/shapebit-mimeapps.list").content_string
    assert "image/tiff=org.gnome.Loupe.desktop" in mimeapps.splitlines()


def test_apps_update_daily(host):
    assert host.file("/usr/lib/systemd/user/timers.target.wants/shapebit-app-update.timer").is_symlink


def test_unfinished_downloads_go_on_at_sign_in(host):
    assert host.file("/usr/lib/systemd/user/graphical-session.target.wants/shapebit-downloads.service").is_symlink


def test_system_update_check_is_installed(host):
    assert host.file("/usr/libexec/shapebit/os-update").mode & 0o111


def test_applications_outside_flatpak_use_the_portals(host):
    assert "GTK_USE_PORTAL=1" in host.file("/usr/lib/environment.d/60-portals.conf").content_string.splitlines()


def test_applications_show_no_window_buttons(sh):
    layout = sh("GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.wm.preferences button-layout")
    assert layout.strip() == "':'"


def test_monospace_font_is_installed(sh):
    # The shell's Theme.mono (packages/fonts).
    assert sh("fc-match -f '%{family[0]}' monospace") == "IBM Plex Mono"


def test_the_desktops_files_are_their_features_packages(sh):
    # packages/: what each feature's Makefile installs, built with the image.
    paths = {"/usr/libexec/shapebit/extra": "shapebit-extras", "/usr/share/shapebit/shell/shell.qml": "shapebit-shell",
             "/usr/share/licenses/shapebit-extras/parakeet/NOTICE": "shapebit-extras",
             "/usr/share/shapebit/compositor/hyprland.lua": "shapebit-windows"}
    assert sh("rpm -qf --qf '%{NAME}\\n' " + " ".join(paths)).split() == list(paths.values())
