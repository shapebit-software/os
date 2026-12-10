"""The booted installer medium, before it installs. The VM attaches the medium
with the serial "medium" and the target disk with the serial "target"."""

import json
import pathlib
import re

import pytest

pytestmark = pytest.mark.system_medium


STUB_INFO = "/sys/firmware/efi/efivars/StubInfo-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"


def disks(sh):
    # One JSON object per line.
    return {disk["id"]: disk for disk in map(json.loads, sh("shapebit-installerctl disks").splitlines())}


def capabilities(sh):
    return json.loads(sh("shapebit-installerctl capabilities"))


def test_installer_preserves_the_system_license_materials(host, sh):
    assert host.file("/usr/share/licenses/shapebit-installer/GPL-3.0-or-later.txt").size > 0
    assert host.file("/usr/share/licenses/llama-server/LICENSE-llamafile").size > 0
    assert host.file("/usr/share/licenses/shapebit-extras/parakeet/LICENSE-smart-turn").size > 0
    assert host.file("/usr/share/licenses/malcontent-libs/COPYING").size > 0
    components = json.loads(sh("/usr/libexec/shapebit/licenses list"))["components"]
    assert {"cage", "wlroots", "shapebit"} <= {c["name"] for c in components}


def test_the_installer_is_an_unchanged_package_at_the_images_version(host, sh):
    version = sh(". /usr/lib/os-release && echo $IMAGE_VERSION").strip()
    assert sh("rpm -q --qf '%{VERSION} %{VENDOR}' shapebit-installer") == f"{version} ShapeBit"
    assert host.run("rpm -V --nomtime shapebit-installer").rc == 0


def test_finished_booting_without_failed_units(host, sh):
    host.run("systemctl is-system-running --wait")
    assert sh("systemctl --failed --no-legend --plain") == ""


def test_booted_from_a_uki(host):
    assert host.file(STUB_INFO).exists


def test_secure_boot_is_enabled(sh):
    assert "SecureBoot enabled" in sh("mokutil --sb-state")


def test_booted_through_shim(sh):
    assert re.search(r"loader:.*/EFI/BOOT/grubx64\.efi", sh("bootctl status 2>/dev/null"), re.I)


def test_images_certificate_is_enrolled(sh):
    assert re.search(r"CN=ShapeBit( Development)? Secure Boot CA$", sh("mokutil --list-enrolled"), re.M)


def test_medium_is_sealed_by_a_composefs_digest(host):
    assert re.search(r"(^| )composefs=[0-9a-f]{128}( |$)", host.file("/proc/cmdline").content_string)


def test_medium_fits_a_usb_drive_sold_as_8_gb(sh):
    # Drive makers count decimal gigabytes, and such a drive may hold no more.
    assert int(sh("blockdev --getsize64 /dev/disk/by-id/virtio-medium")) <= 8_000_000_000


def test_payload_is_readable(sh):
    # That the files exist says nothing: fs-verity can refuse to open one, as the
    # install then would. Every blob is read, not only listed.
    assert "blobs" in sh("ls /usr/share/installer/image")
    sh("find /usr/share/installer/image -type f -exec cat {} + >/dev/null")


@pytest.mark.parametrize("unit", ["shapebit-installer-backend", "shapebit-installer"])
def test_installer_is_running(host, unit):
    assert host.service(unit).is_running


def test_installer_has_the_screen_no_login_screen(host):
    assert not host.package("sddm").is_installed


def test_medium_has_no_desktop(host):
    # Only what the medium boots and installs with (the installer stage of the Containerfile).
    for package in ["shapebit-desktop", "shapebit-shell", "hyprland", "llama-server", "flatpak"]:
        assert not host.package(package).is_installed
    # What the medium's composition requires stays (medium.spec).
    for package in ["glibc-all-langpacks"]:
        assert host.package(package).is_installed


def test_installer_took_the_screen_from_the_splash(host, wait_until):
    # The splash quit, leaving its picture, without plymouth-quit.service,
    # which clears the screen first.
    assert wait_until(lambda: host.run("plymouth --ping").rc != 0)
    assert host.run("systemctl show -p ActiveState --value plymouth-quit").stdout.strip() == "inactive"


def test_ui_runs_as_an_unprivileged_user(host, wait_until):
    # cage starts the UI once shapebit-installer.service is up, so it may take a moment.
    def users():
        return set(host.run("ps -o user:32= -p \"$(pidof shapebit-installer)\"").stdout.split())

    assert wait_until(lambda: users() == {"shapebit-installer"})


def test_backend_finds_uefi_and_a_tpm2(sh):
    found = capabilities(sh)
    assert found["tpm2"] is True and found["uefi"] is True


def test_backend_offers_the_systems_locales(sh):
    assert "en_US.UTF-8" in capabilities(sh)["locales"]


def test_target_disk_is_eligible(sh):
    assert disks(sh)["serial-target"]["eligible"] is True


def test_medium_itself_is_not_eligible(sh):
    assert disks(sh)["serial-medium"]["eligible"] is False


def test_other_users_cannot_reach_the_backend(succeeds):
    assert not succeeds("setpriv --reuid nobody --regid nobody --clear-groups shapebit-installerctl disks")


# What the medium holds of ShapeBit's: its composition, the packages it needs
# (medium.spec), each of which needs nothing of ShapeBit's that the medium lacks.
COMPOSITION = {"shapebit-medium"} | set(re.findall(r"^Requires:\s*(shapebit-\S+) = ",
                                                  (pathlib.Path(__file__).parent / "medium.spec").read_text(), re.M))


def test_the_medium_holds_its_composition_each_at_the_images_version(sh):
    lines = sh("rpm -qa --qf '%{NAME} %{VERSION} %{VENDOR}\\n'").splitlines()
    own = {line.split()[0]: line.split()[1] for line in lines if line.endswith(" ShapeBit")}
    version = sh(". /usr/lib/os-release && echo $IMAGE_VERSION").strip()
    assert set(own) == COMPOSITION
    assert set(own.values()) == {version}
