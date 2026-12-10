"""packages/updates/updater/os-update: which release it stages, drops, or
lets the person go back to, and the update metadata it trusts."""

import contextlib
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
        self.slot = "k1"
        self.calls = []
        self.log = None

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

    def drop_rollback(self):
        self.calls.append(("drop_rollback",))
        self.rollback_, self.queued = None, False

    def slot_key(self):
        return self.slot

    def hand_over(self, chain, download):
        self.calls.append(("hand_over", [info.unrecognized_fields["custom"]["to"] for info in chain]))

    def drop_handovers(self):
        self.calls.append(("drop_handovers",))


def target(digest, version="202612081200", minimum="", pcr_key=""):
    return {"digest": digest, "version": version, "minimum": minimum, "pcr_key": pcr_key}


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


@pytest.mark.parametrize("version, minimum, dropped", [
    ("202612011200", "202612081200", True),   # below the minimum
    ("202612081200", "202612081200", False),  # at the minimum
    ("202612011200", "", False),              # no minimum
    ("", "202612081200", False),              # a version this computer never learned
])
def test_a_previous_release_below_the_minimum_is_deleted(tmp_path, version, minimum, dropped):
    records = os_update.Records(tmp_path)
    records.remember(C, version)
    bootc = FakeBootc(booted=A, rollback=C, queued=True)
    os_update.drop_below_minimum(bootc, records, target(B, "202612081200", minimum))
    assert bootc.calls == ([("drop_rollback",)] if dropped else [])


def test_without_a_previous_release_nothing_is_deleted(tmp_path):
    bootc = FakeBootc(booted=A)
    os_update.drop_below_minimum(bootc, os_update.Records(tmp_path), target(B, minimum="202612081200"))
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


def test_the_slot_key_is_the_fingerprint_of_the_tpm2_slots_public_key():
    import base64
    import hashlib

    pem = b"-----BEGIN PUBLIC KEY-----\nkey\n-----END PUBLIC KEY-----\n"
    header = {"tokens": {"0": {"type": "systemd-recovery", "keyslots": ["1"]},
                         "1": {"type": "systemd-tpm2", "tpm2_pubkey": base64.b64encode(pem).decode()}}}
    assert os_update.slot_key(header) == hashlib.sha256(pem).hexdigest()
    assert os_update.slot_key({"tokens": {}}) is None


class Handovers:
    """Update metadata's handover targets: from each key to the next."""

    def __init__(self, *steps):
        self.steps = dict(steps)

    def get_targetinfo(self, name):
        from tuf.api.metadata import TargetFile

        key = name.removeprefix("handover-").removesuffix(".efi")
        if key not in self.steps:
            return None
        return TargetFile(3, {"sha256": "0" * 64}, name, {"custom": {"to": self.steps[key]}})

    download_target = None


def test_the_handover_chain_walks_from_the_slots_key_to_the_releases():
    chain = os_update.handover_chain(Handovers(("k1", "k2"), ("k2", "k3"), ("k0", "k1")).get_targetinfo, "k1", "k3")
    assert [info.path for info in chain] == ["handover-k1.efi", "handover-k2.efi"]
    assert os_update.handover_chain(Handovers().get_targetinfo, "k1", "k1") == []


def test_a_missing_or_endless_handover_chain_is_refused():
    with pytest.raises(RuntimeError, match="no handover"):
        os_update.handover_chain(Handovers(("k1", "k2")).get_targetinfo, "k1", "k3")
    with pytest.raises(RuntimeError, match="Too many"):
        os_update.handover_chain(Handovers(("k1", "k2"), ("k2", "k1")).get_targetinfo, "k1", "k3")


@pytest.mark.parametrize("state", ["ready", "current"])
def test_handovers_start_first_when_the_next_release_wants_another_pcr_key(state):
    bootc = FakeBootc()
    os_update.hand_over(bootc, Handovers(("k1", "k2"), ("k2", "k3")), target(B, pcr_key="k3"), state)
    assert bootc.calls == [("hand_over", ["k2", "k3"])]


@pytest.mark.parametrize("pcr_key, slot", [("k1", "k1"), ("", "k1"), ("k3", None)])
def test_handovers_are_dropped_when_the_slot_already_trusts_the_key(pcr_key, slot):
    bootc = FakeBootc()
    bootc.slot = slot
    os_update.hand_over(bootc, Handovers(), target(B, pcr_key=pcr_key), "ready")
    assert bootc.calls == [("drop_handovers",)]


def test_no_handover_is_placed_while_an_older_release_starts_next():
    bootc = FakeBootc()
    os_update.hand_over(bootc, Handovers(("k1", "k3")), target(B, pcr_key="k3"), "back")
    assert bootc.calls == []


class EspBootc(os_update.Bootc):
    """bootc on an ESP that is a folder; the commands it runs, recorded."""

    def __init__(self, esp):
        super().__init__(log=None)
        self.folder, self.commands = esp, []

    @contextlib.contextmanager
    def esp(self):
        yield self.folder

    def run(self, *command, capture=False):
        self.commands.append(command)


def test_handover_images_are_placed_in_order_and_the_first_starts_next(tmp_path):
    from tuf.api.metadata import TargetFile

    (tmp_path / "EFI/Linux/bootc").mkdir(parents=True)
    (tmp_path / "EFI/Linux/bootc/bootc_composefs-one.efi").write_bytes(b"release")
    (tmp_path / "EFI/Linux/handover-03.efi").write_bytes(b"left from before")
    images = {"handover-k1.efi": b"first", "handover-k2.efi": b"second"}
    chain = [TargetFile.from_data(name, data) for name, data in images.items()]
    downloads = []

    def download(info, path):
        downloads.append(info.path)
        pathlib.Path(path).write_bytes(images[info.path])

    bootc = EspBootc(tmp_path)
    bootc.log = open(tmp_path / "log", "w")
    bootc.hand_over(chain, download)
    images_there = lambda: sorted(p.name for p in (tmp_path / "EFI/Linux").glob("*.efi"))  # noqa: E731
    assert images_there() == ["handover-01.efi", "handover-02.efi"]
    assert (tmp_path / "EFI/Linux/handover-02.efi").read_bytes() == b"second"
    assert bootc.commands == [("bootctl", "set-oneshot", "handover-01.efi")]
    # A later check downloads nothing that is in place; once the key moved,
    # the images go.
    bootc.hand_over(chain, download)
    assert downloads == ["handover-k1.efi", "handover-k2.efi"]
    bootc.drop_handovers()
    assert images_there() == [] and (tmp_path / "EFI/Linux/bootc/bootc_composefs-one.efi").exists()


# The update metadata, as release/metadata/metadata.py publishes it.
tuf = pytest.importorskip("tuf.api.metadata")
from securesystemslib.signer import CryptoSigner  # noqa: E402
from tuf.api.exceptions import (DownloadHTTPError, ExpiredMetadataError, LengthOrHashMismatchError,  # noqa: E402
                                UnsignedMetadataError)
from tuf.ngclient import FetcherInterface  # noqa: E402

URL = "https://updates.example.org/"
HANDOVER = b"a handover image"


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

    signer = signer or CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1")
    expires = datetime.datetime.now(datetime.UTC).replace(microsecond=0) + datetime.timedelta(days=days)
    root = Root(expires=expires, consistent_snapshot=False)
    for role in ("root", "targets", "snapshot", "timestamp"):
        root.add_key(signer.public_key, role)
    targets = Targets(expires=expires)
    hexdigest = digest.split(":")[1]
    targets.targets[os_update.TARGET] = TargetFile(
        1234, {"sha256": hexdigest}, os_update.TARGET, {"custom": {"version": version, "minimum": "", "pcr_key": "k2"}})
    handover = TargetFile.from_data("handover-k1.efi", HANDOVER)
    handover.unrecognized_fields["custom"] = {"to": "k2"}
    targets.targets[handover.path] = handover
    snapshot = Snapshot(expires=expires, meta={"targets.json": MetaFile(1)})
    timestamp = Timestamp(expires=expires, snapshot_meta=MetaFile(1))
    directory.mkdir(parents=True, exist_ok=True)
    (directory / handover.path).write_bytes(HANDOVER)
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
    found = os_update.fetch_target(os_update.metadata(settings, tmp_path / "kept", fetcher))
    assert found == target(B, pcr_key="k2")
    assert (tmp_path / "kept/root.json").exists()
    # Later checks start from the root kept, not the shipped one.
    pathlib.Path(settings["root"]).write_text("not read")
    assert os_update.fetch_target(os_update.metadata(settings, tmp_path / "kept", fetcher)) == target(B, pcr_key="k2")


def test_a_handover_image_is_downloaded_from_beside_the_metadata_and_checked(tmp_path, served):
    settings, fetcher = served
    updater = os_update.metadata(settings, tmp_path / "kept", fetcher)
    chain = os_update.handover_chain(updater.get_targetinfo, "k1", "k2")
    updater.download_target(chain[0], str(tmp_path / "handover.efi"))
    assert (tmp_path / "handover.efi").read_bytes() == HANDOVER
    (tmp_path / "served/handover-k1.efi").write_bytes(b"another")
    with pytest.raises(LengthOrHashMismatchError):
        updater.download_target(chain[0], str(tmp_path / "other.efi"))


def test_metadata_signed_by_another_key_is_refused(tmp_path, served):
    settings, fetcher = served
    shipped = pathlib.Path(settings["root"]).read_bytes()
    publish(tmp_path / "served", C, "202612091200")
    pathlib.Path(settings["root"]).write_bytes(shipped)
    with pytest.raises(UnsignedMetadataError):
        os_update.metadata(settings, tmp_path / "kept", fetcher)


def test_expired_metadata_is_refused(tmp_path):
    publish(tmp_path / "served", B, "202612081200", days=-1)
    settings = {**os_update.DEFAULTS, "metadata": URL, "root": str(tmp_path / "served/1.root.json")}
    with pytest.raises(ExpiredMetadataError):
        os_update.metadata(settings, tmp_path / "kept", Folder(tmp_path / "served"))

