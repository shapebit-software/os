"""The installed system: services that run without anyone signed in."""

import json

import pytest

pytestmark = pytest.mark.system_installed


@pytest.mark.parametrize("unit", ["sddm", "NetworkManager", "systemd-homed", "shapebit-os-update.timer", "shapebit-firewall", "chronyd"])
def test_unit_is_running(host, unit):
    assert host.service(unit).is_running


def test_login_screen_shows_its_greeter(succeeds, wait_until):
    # SDDM starts its greeter after the system reports that it is up.
    assert wait_until(lambda: succeeds("pgrep -u sddm -f sddm-greeter"))


def test_login_screen_runs_in_hyprland_not_weston(succeeds, wait_until):
    # Weston showed the greeter without a cursor.
    assert wait_until(lambda: succeeds("pgrep -u sddm -x Hyprland"))
    assert not succeeds("pgrep -u sddm -x weston")


def test_battery_service_answers(sh):
    sh("busctl call org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.DBus.Peer Ping")


def test_system_update_status_is_there_for_the_shell(host):
    assert isinstance(json.loads(host.file("/run/shapebit/os-update/status.json").content_string), dict)
