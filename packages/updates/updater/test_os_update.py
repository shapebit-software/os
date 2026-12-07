"""packages/updates/updater/os-update: which release it stages, drops, or
lets the person go back to, and the update metadata it trusts."""

import datetime
import importlib.machinery
import importlib.util
import pathlib

import pytest
from testkit import package_dir

pytestmark = pytest.mark.unit

loader = importlib.machinery.SourceFileLoader("os_update", str(package_dir(__file__) / "updater" / "os-update"))
spec = importlib.util.spec_from_loader("os_update", loader)
os_update = importlib.util.module_from_spec(spec)
loader.exec_module(os_update)

IMAGE = "ghcr.io/shapebit-software/desktop"
A, B, C = (f"sha256:{n * 64}" for n in "abc")


class FakeBootc:
    """bootc's releases as the tests set them; what os-update asked for, in
    order. A rollback with a staged release discards it and queues the
    previous one; with one queued, takes that back (bootc 1.17)."""

    def __init__(self, booted=A, staged=None, rollback=None, queued=False):
        self.booted, self.staged, self.rollback_, self.queued = booted, staged, rollback, queued
        self.calls = []

    def status(self):
        return {"booted": self.booted, "staged": self.staged, "rollback": self.rollback_, "queued": self.queued,
                "image": f"{IMAGE}:latest", "staged_image": f"{IMAGE}:latest"}

    def switch(self, ref):
        self.calls.append(("switch", ref))
        self.staged = ref.split("@")[1]

    def rollback(self):
        self.calls.append(("rollback",))
        if self.staged:
            self.staged, self.queued = None, True
        else:
            self.queued = not self.queued

    def drop_staged(self):
        self.calls.append(("drop",))
        self.rollback()
        self.rollback()

    def free_esp(self):
        self.calls.append(("free_esp",))


def target(digest, version="202612081200", minimum=""):
    return {"digest": digest, "version": version, "minimum": minimum}


def test_a_new_release_is_staged_by_digest_after_freeing_the_esp():
    bootc = FakeBootc(booted=A, rollback=C)
    assert os_update.follow(bootc, IMAGE, target(B)) == ("ready", "202612081200")
    assert bootc.calls == [("free_esp",), ("switch", f"{IMAGE}@{B}")]


def test_the_running_release_is_current():
    bootc = FakeBootc(booted=A)
    assert os_update.follow(bootc, IMAGE, target(A)) == ("current", "")
    assert bootc.calls == []


def test_a_staged_release_that_is_named_stays():
    bootc = FakeBootc(booted=A, staged=B)
    assert os_update.follow(bootc, IMAGE, target(B)) == ("ready", "202612081200")
    assert bootc.calls == []


def test_a_withdrawn_staged_release_is_dropped():
    # Undo named the running release again: the staged one must not start.
    bootc = FakeBootc(booted=A, staged=B, rollback=C)
    assert os_update.follow(bootc, IMAGE, target(A)) == ("current", "")
    assert bootc.calls == [("drop",), ("rollback",), ("rollback",)]
    assert (bootc.staged, bootc.queued) == (None, False)


def test_a_staged_release_is_replaced_once_the_esp_has_room():
    bootc = FakeBootc(booted=A, staged=B)
    assert os_update.follow(bootc, IMAGE, target(C)) == ("ready", "202612081200")
    assert bootc.calls[0] == ("drop",)
    assert bootc.calls[-2:] == [("free_esp",), ("switch", f"{IMAGE}@{C}")]


def test_an_undo_to_the_previous_release_starts_it_next():
    bootc = FakeBootc(booted=A, rollback=C)
    assert os_update.follow(bootc, IMAGE, target(C, "202612011200")) == ("ready", "202612011200")
    assert bootc.calls == [("rollback",)]
    # The next check leaves the queued rollback as it is.
    bootc.calls.clear()
    assert os_update.follow(bootc, IMAGE, target(C, "202612011200")) == ("ready", "202612011200")
    assert bootc.calls == []


def test_going_back_that_the_person_chose_is_left_to_the_restart():
    bootc = FakeBootc(booted=A, rollback=C, queued=True)
    assert os_update.follow(bootc, IMAGE, target(A)) == ("back", "")
    assert bootc.calls == []


@pytest.mark.parametrize("version, minimum, allowed", [
    ("202612011200", "", True),
    ("202612011200", "202612011200", True),
    ("202611011200", "202612011200", False),  # below the minimum
    ("202612091200", "", False),  # newer than the named release: withdrawn
    ("", "", False),  # unknown
])  # fmt: skip
def test_going_back_is_allowed_only_between_the_minimum_and_the_named_release(version, minimum, allowed):
    assert os_update.may_go_back(version, target(A, "202612081200", minimum)) is allowed


def test_without_metadata_going_back_is_allowed():
    assert os_update.may_go_back("", None)


def test_the_previous_release_is_offered_only_when_allowed(tmp_path):
    records = os_update.Records(tmp_path)
    records.remember(C, "202612091200")
    records.target = target(A)
    status = os_update.Status(FakeBootc(booted=A, rollback=C), records, tmp_path / "status.json")
    assert status.previous() is False
    records.remember(B, "202612011200")
    assert os_update.Status(FakeBootc(booted=A, rollback=B), records).previous() is True
    status.write("current")
    assert '"previous": false' in (tmp_path / "status.json").read_text()


@pytest.mark.parametrize("ref", [
    f"{IMAGE}:latest", f"{IMAGE}@{A}", f"{IMAGE}:latest@{A}", IMAGE,
])  # fmt: skip
def test_the_repository_is_the_reference_without_tag_or_digest(ref):
    assert os_update.repository(ref) == IMAGE


def test_a_registry_port_is_not_a_tag():
    assert os_update.repository("10.0.2.2:5000/desktop:next") == "10.0.2.2:5000/desktop"


def test_the_configuration_overrides_the_defaults(tmp_path):
    (tmp_path / "os-update.conf").write_text('image = "10.0.2.2:5000/desktop"\n')
    settings = os_update.config(tmp_path / "os-update.conf")
    assert settings["image"] == "10.0.2.2:5000/desktop"
    assert settings["metadata"] == os_update.DEFAULTS["metadata"]
    assert os_update.config(tmp_path / "missing")["image"] == IMAGE


def test_only_boot_images_no_entry_names_are_removed(tmp_path):
    entries, images = tmp_path / "loader/entries", tmp_path / "EFI/Linux/bootc"
    entries.mkdir(parents=True)
    images.mkdir(parents=True)
    for name in ("one", "two", "dropped"):
        (images / f"bootc_composefs-{name}.efi").touch()
    (entries / "bootc-1.conf").write_text("title ShapeBit\nuki /EFI/Linux/bootc/bootc_composefs-one.efi\n")
    (entries / "bootc-2.conf").write_text("title ShapeBit\nuki /EFI/Linux/bootc/bootc_composefs-two.efi\n")
    assert os_update.unreferenced(tmp_path) == [images / "bootc_composefs-dropped.efi"]
    for entry in entries.iterdir():
        entry.unlink()
    assert os_update.unreferenced(tmp_path) == [], "without entries, nothing is removed"


# The update metadata, as release/metadata/metadata.py publishes it.
tuf = pytest.importorskip("tuf.api.metadata")
from securesystemslib.signer import CryptoSigner  # noqa: E402
from tuf.api.exceptions import DownloadHTTPError, ExpiredMetadataError, UnsignedMetadataError  # noqa: E402
from tuf.ngclient import FetcherInterface  # noqa: E402

URL = "https://updates.example.org/"


class Folder(FetcherInterface):
    def __init__(self, directory):
        self.directory = directory

    def _fetch(self, url):
        path = self.directory / url.removeprefix(URL)
        if not path.is_file():
            raise DownloadHTTPError(f"{url} not found", 404)
        return iter([path.read_bytes()])


def publish(directory, digest, version, days=7, signer=None):
    """Root 1 and targets, snapshot and timestamp naming DIGEST, signed by
    one key, into DIRECTORY; returns the key."""
    from tuf.api.metadata import Metadata, MetaFile, Root, Snapshot, TargetFile, Targets, Timestamp

    signer = signer or CryptoSigner.generate_ed25519()
    expires = datetime.datetime.now(datetime.UTC).replace(microsecond=0) + datetime.timedelta(days=days)
    root = Root(expires=expires, consistent_snapshot=False)
    for role in ("root", "targets", "snapshot", "timestamp"):
        root.add_key(signer.public_key, role)
    targets = Targets(expires=expires)
    hexdigest = digest.split(":")[1]
    targets.targets[os_update.TARGET] = TargetFile(
        1234, {"sha256": hexdigest}, os_update.TARGET, {"custom": {"version": version, "minimum": ""}})
    snapshot = Snapshot(expires=expires, meta={"targets.json": MetaFile(1)})
    timestamp = Timestamp(expires=expires, snapshot_meta=MetaFile(1))
    directory.mkdir(parents=True, exist_ok=True)
    for name, signed in (("1.root.json", root), ("targets.json", targets), ("snapshot.json", snapshot),
                         ("timestamp.json", timestamp)):
        metadata = Metadata(signed)
        metadata.sign(signer)
        metadata.to_file(str(directory / name))
    return signer


@pytest.fixture
def served(tmp_path):
    publish(tmp_path / "served", B, "202612081200")
    settings = {**os_update.DEFAULTS, "metadata": URL, "root": str(tmp_path / "served/1.root.json")}
    return settings, Folder(tmp_path / "served")


def test_the_named_release_is_read_from_the_shipped_root(tmp_path, served):
    settings, fetcher = served
    found = os_update.fetch_target(settings, tmp_path / "kept", fetcher)
    assert found == target(B)
    assert (tmp_path / "kept/root.json").exists()
    # Later checks start from the root kept, not the shipped one.
    pathlib.Path(settings["root"]).write_text("not read")
    assert os_update.fetch_target(settings, tmp_path / "kept", fetcher) == target(B)


def test_metadata_signed_by_another_key_is_refused(tmp_path, served):
    settings, fetcher = served
    shipped = pathlib.Path(settings["root"]).read_bytes()
    publish(tmp_path / "served", C, "202612091200")
    pathlib.Path(settings["root"]).write_bytes(shipped)
    with pytest.raises(UnsignedMetadataError):
        os_update.fetch_target(settings, tmp_path / "kept", fetcher)


def test_expired_metadata_is_refused(tmp_path):
    publish(tmp_path / "served", B, "202612081200", days=-1)
    settings = {**os_update.DEFAULTS, "metadata": URL, "root": str(tmp_path / "served/1.root.json")}
    with pytest.raises(ExpiredMetadataError):
        os_update.fetch_target(settings, tmp_path / "kept", Folder(tmp_path / "served"))

