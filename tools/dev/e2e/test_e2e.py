"""dev e2e (tools/dev/e2e/e2e.py), on made-up runs."""

import json
import re

import pytest

import e2e as run


def run_vars(tmp_path, *flow):
    record = tmp_path / "medium.img.json"
    record.write_text(json.dumps({"image_digest": "sha256:abc"}))
    key = tmp_path / "id.pub"
    key.write_bytes(b"ssh-ed25519 AAAA")
    return run.run_vars(record, key, "dev", "7G", "/medium.img", tmp_path / "pool", *flow)


def test_vars_add_the_runs_values_to_the_fixed_ones(tmp_path):
    values = run_vars(tmp_path)
    assert values["DISTRI"] == "shapebit"
    assert values["HDDSIZEGB_1"] == 7
    assert values["HDDSIZEGB_2"] == 256
    assert values["OWNER_NAME"] == "dev"
    assert values["IMAGE_DIGEST"] == "sha256:abc"
    assert "ssh.authorized_keys.root=c3NoLWVkMjU1MTkgQUFBQQ== " in values["QEMU_APPEND"]
    assert "io.systemd.credential:ssh.listen=22 " in values["QEMU_APPEND"]
    assert "systemd.unit-dropin.sshd-extra.socket=" in values["QEMU_APPEND"]


def test_vars_name_the_runs_paths(tmp_path):
    values = run_vars(tmp_path)
    assert (values["CASEDIR"], values["HDD_1"]) == (str(tmp_path / "pool/case"), "/medium.img")
    assert values["NEEDLES_DIR"] == str(tmp_path / "pool/case/needles")
    assert values["QEMUTPM_PATH_PREFIX"] == str(tmp_path / "pool/tpm")


def test_the_case_holds_the_tests_and_their_needles(tmp_path):
    run.assemble(tmp_path)
    assert (tmp_path / "main.pm").exists() and (tmp_path / "lib" / "sut.py").exists()
    assert (tmp_path / "tests" / "install.py").exists()
    assert (tmp_path / "needles" / "desktop.png").exists()
    # Their own tests stay behind.
    assert not list(tmp_path.rglob("test_*.py"))


def test_every_module_that_main_pm_loads_is_in_the_case(tmp_path):
    run.assemble(tmp_path)
    text = (tmp_path / "main.pm").read_text()
    # The qw() lists, and the IDs quoted inside a flow's brackets.
    modules = [name for words in re.findall(r"qw\(([^)]*)\)", text) for name in words.split()]
    modules += [name for inside in re.findall(r"\[([^\]]*)\]", text) for name in re.findall(r"'(\w+)'", inside)]
    assert "settings" in modules and "update" in modules
    assert [m for m in modules if not (tmp_path / "tests" / f"{m}.py").exists()] == []


def test_every_needle_has_its_picture_and_its_areas():
    needles = run.E2E / "needles"
    assert sorted(p.stem for p in needles.glob("*.json")) == sorted(p.stem for p in needles.glob("*.png"))


def test_openqa_boots_the_firmware_of_every_test_machine(tmp_path):
    # With edk2-ovmf's 2 MB build, the installer's check that the TPM unlocks
    # the new volume fails, so a firmware that only some machines have hides or
    # causes that.
    values = run_vars(tmp_path)
    assert (values["UEFI_PFLASH_CODE"], values["UEFI_PFLASH_VARS"]) == (
        run.machines.FIRMWARE_CODE, run.machines.FIRMWARE_VARS)
    assert "_4M." in values["UEFI_PFLASH_CODE"]


def test_install_is_the_flow_by_default(tmp_path):
    values = run_vars(tmp_path)
    assert values["FLOW"] == "install"
    assert "UPDATE_DIGEST" not in values


def test_update_moves_to_the_digest_given(tmp_path):
    values = run_vars(tmp_path, "update", "sha256:new")
    assert values["FLOW"] == "update"
    assert values["UPDATE_DIGEST"] == "sha256:new"
    assert values["CANDIDATE"] == str(tmp_path / "pool/candidate")
    assert values["IMAGE_DIGEST"] == "sha256:abc"


@pytest.mark.parametrize("flow", [("update", ""), ("install", "sha256:new"), ("upgrade", "")])
def test_a_flow_needs_its_digest_and_only_it(tmp_path, flow):
    with pytest.raises(ValueError):
        run_vars(tmp_path, *flow)


def test_owner_password_can_be_typed_and_is_new_for_each_run(tmp_path):
    first, second = run_vars(tmp_path)["OWNER_PASSWORD"], run_vars(tmp_path)["OWNER_PASSWORD"]
    assert first.isalnum() and first.isascii()
    assert first != second


def results(tmp_path, *outcomes):
    for number, outcome in enumerate(outcomes):
        (tmp_path / f"result-{number}.json").write_text(json.dumps({"result": outcome}))
    return tmp_path


def test_check_passes_when_every_module_passed(tmp_path):
    assert run.passed(results(tmp_path, "ok", "ok"))


def test_check_fails_when_a_module_failed(tmp_path):
    assert not run.passed(results(tmp_path, "ok", "fail"))


def test_check_fails_when_no_module_ran(tmp_path):
    assert not run.passed(tmp_path)
