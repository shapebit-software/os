"""publish.py: the first root, which a second run publishes unchanged, and the
check after each upload; with the commands that GitHub and the engine would
run recorded, not run."""

import json
import pathlib
import subprocess

import pytest

import publish

ROOT = b'{"signed": {"_type": "root", "version": 1}}'


@pytest.fixture
def commands(monkeypatch, tmp_path):
    """The commands run, in order; the release update-metadata exists when
    commands.release is True."""
    class Ran(list):
        release = False

    ran = Ran()
    monkeypatch.setattr(publish, "TRUSTED_ROOT", tmp_path / "root.json")
    monkeypatch.setattr(publish, "ROOT", tmp_path)
    monkeypatch.setattr(publish, "build_image", lambda: ran.append(("build",)))
    monkeypatch.setattr(publish, "published", lambda: ran.release)

    def run(*args, **kwargs):
        ran.append(args[:3])
        if args[:3] in (("gh", "release", "create"), ("gh", "release", "upload")):
            ran.uploaded = pathlib.Path(args[-1]).read_bytes()

    def metadata(work, command, *args, **kwargs):
        ran.append(("sign", command))
        (pathlib.Path(work) / "1.root.json").write_bytes(ROOT)

    monkeypatch.setattr(publish, "run", run)
    monkeypatch.setattr(publish, "metadata", metadata)
    return ran


def test_the_first_root_is_signed_written_and_published(commands, tmp_path):
    publish.root("root.key", "release.pub", "renewal.pub")
    assert ("sign", "root") in commands
    assert ("gh", "release", "create") in commands
    assert (tmp_path / "root.json").read_bytes() == commands.uploaded == ROOT


def test_a_second_run_publishes_the_written_root_unchanged(commands, tmp_path):
    # As after a run that signed the root, then failed before publishing it.
    (tmp_path / "root.json").write_bytes(ROOT)
    commands.release = True
    publish.root("root.key", "release.pub", "renewal.pub")
    assert ("sign", "root") not in commands
    assert ("gh", "release", "upload") in commands
    assert commands.uploaded == ROOT


def test_the_check_reports_what_computers_find(monkeypatch):
    monkeypatch.setattr(publish, "build_image", lambda: None)
    monkeypatch.setenv("ENGINE", "docker")
    found = {"digest": "sha256:" + "a" * 64, "version": "202612081200", "minimum": ""}
    monkeypatch.setattr(subprocess, "run", lambda *a, **k: subprocess.CompletedProcess(a, 0, json.dumps(found)))
    assert publish.check() == found


def test_the_check_fails_after_its_attempts(monkeypatch):
    monkeypatch.setattr(publish, "build_image", lambda: None)
    monkeypatch.setenv("ENGINE", "docker")
    attempts = []
    monkeypatch.setattr(subprocess, "run", lambda *a, **k: attempts.append(a) or subprocess.CompletedProcess(a, 1, ""))
    with pytest.raises(SystemExit, match="would not find"):
        publish.check(attempts=2, delay=0)
    assert len(attempts) == 2


def test_a_handover_image_is_uploaded_before_the_files_that_name_it(commands, monkeypatch, tmp_path):
    monkeypatch.setenv("RELEASE_KEY", "release")
    monkeypatch.setenv("RENEWAL_KEY", "renewal")
    monkeypatch.setattr(publish, "check", lambda: None)
    monkeypatch.setattr(publish, "download", lambda work: None)
    image = tmp_path / "handover.efi"
    image.write_bytes(b"a handover image")
    uploads = []
    monkeypatch.setattr(publish, "upload", lambda work, names: uploads.extend(names))
    publish.handover(image, "k1", "k2")
    assert ("sign", "handover") in commands
    assert uploads == ["handover-k1.efi", "targets.json", "snapshot.json", "timestamp.json"]


def root_file(version, targets):
    roles = {role: {"keyids": [key], "threshold": 1} for role, key in
             (("root", "r"), ("targets", targets), ("snapshot", "n"), ("timestamp", "n"))}
    return json.dumps({"signed": {"_type": "root", "version": version, "roles": roles}})


@pytest.mark.parametrize("targets, checked", [("t", True), ("t2", False)])
def test_the_next_root_is_published_and_checked_unless_a_files_key_changed(monkeypatch, tmp_path, targets, checked):
    keys = tmp_path / "keys"
    keys.mkdir()
    for name in ("release-root.key", "release-root.pub", "release-root-2.key", "release-root-2.pub"):
        (keys / name).write_text(name)
    signed, uploads, checks = [], [], []
    monkeypatch.setattr(publish, "build_image", lambda: None)
    monkeypatch.setattr(publish, "download", lambda work: (pathlib.Path(work) / "1.root.json").write_text(root_file(1, "t")))

    def metadata(work, command, *args, **kwargs):
        signed.append(args)
        (pathlib.Path(work) / "2.root.json").write_text(root_file(2, targets))

    monkeypatch.setattr(publish, "metadata", metadata)
    monkeypatch.setattr(publish, "upload", lambda work, names: uploads.extend(names))
    monkeypatch.setattr(publish, "check", lambda: checks.append(True))
    publish.rotate(keys)
    [args] = signed
    assert {arg for arg in args if arg.startswith("--sign=")} == \
        {"--sign=/files/release-root.key", "--sign=/files/release-root-2.key"}
    assert uploads == ["2.root.json"]
    assert bool(checks) is checked
