"""Download and stage a newer build, restart into it, and roll back to the
build before. Runs after test_to_next.py, on the next build."""

import json

import pytest

pytestmark = pytest.mark.system_update(when="after")


def test_os_update_downloads_and_stages_a_newer_build(setting, publish, check_for_update):
    publish("next2")
    assert check_for_update() == f"ready {setting('NEXT2_VERSION')}"


def test_restarting_boots_the_downloaded_build(machine, setting, running, sh):
    # next2 is signed with a newly issued Secure Boot key of the same CA
    # (the Makefile's RENEWED_KEYS): shim measures the CA into PCR 7, which
    # the TPM slot is bound to, so the disk unlocks as before.
    pcr7 = sh("cat /sys/class/tpm/tpm0/pcr-sha256/7")
    machine.reboot()
    assert running() == setting("NEXT2_VERSION")
    assert sh("cat /sys/class/tpm/tpm0/pcr-sha256/7") == pcr7


def test_rollback_boots_the_previous_build(machine, sh, setting, running):
    assert json.loads(sh("bootc status --format=json"))["status"]["rollback"] is not None
    sh("bootc rollback")
    machine.reboot()
    assert running() == setting("NEXT_VERSION")


def test_machine_state_survives_the_rollback(state_survives):
    state_survives()
