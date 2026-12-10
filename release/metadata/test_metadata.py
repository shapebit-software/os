"""metadata.py: the update metadata, made and named as releases do, then
checked as computers check it, through The Update Framework's client, with a
fetcher that reads a folder instead of the network."""

import datetime
import os
import shutil
import subprocess
import tempfile
import pathlib

import pytest
from securesystemslib.signer import CryptoSigner
from tuf.api import exceptions
from tuf.ngclient import FetcherInterface

import metadata

DIGEST = "sha256:" + "a" * 64
OLDER = "sha256:" + "b" * 64
URL = "https://updates.example.org/"


class Folder(FetcherInterface):
    """Serves the files of a folder at URL, as the published release does."""

    def __init__(self, directory):
        self.directory = pathlib.Path(directory)

    def _fetch(self, url):
        path = self.directory / url.removeprefix(URL)
        if not path.is_file():
            raise exceptions.DownloadHTTPError(f"{url} not found", 404)
        return iter([path.read_bytes()])


@pytest.mark.integration
def test_generated_keys_load_in_the_release_signer(tmp_path):
    keys_dir = tmp_path / "keys"
    env = os.environ | {"KEYS_DIR": str(keys_dir), "PATH": f"{tmp_path}:{os.environ['PATH']}"}
    # Supply a test passphrase for each encrypted root without a terminal.
    openssl = tmp_path / "openssl"
    openssl.write_text("#!/bin/sh\n"
                       'case " $* " in *" -aes-256-cbc "*) set -- "$@" -pass pass:disposable-test-key ;; esac\n'
                       f'exec "{shutil.which("openssl")}" "$@"\n')
    openssl.chmod(0o755)
    generate = pathlib.Path(__file__).resolve().parents[1] / "keys.sh"
    subprocess.run([generate], env=env, check=True)
    for name in ("release-root", "release-root-2", "release", "renewal"):
        password = b"disposable-test-key" if name.startswith("release-root") else None
        signer = metadata.signer((keys_dir / f"{name}.key").read_bytes(), password)
        public = metadata.public_key((keys_dir / f"{name}.pub").read_bytes())
        assert signer.public_key == public
        assert public.scheme == "ml-dsa-65/1"
        public.verify_signature(signer.sign(b"metadata"), b"metadata")
    original = {p: p.read_bytes() for p in keys_dir.iterdir()}
    subprocess.run([generate], env=env, check=True)
    assert original == {p: p.read_bytes() for p in keys_dir.iterdir()}


@pytest.fixture
def keys():
    return {role: CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1") for role in ("root", "release", "renewal")}


@pytest.fixture
def published(tmp_path, keys):
    """A folder with root.json version 1, as metadata.py root makes it."""
    root = metadata.new_root(keys["root"].public_key, keys["release"].public_key, keys["renewal"].public_key,
                             metadata.now())
    metadata.sign(root, keys["root"], tmp_path / "1.root.json")
    return tmp_path


def name(directory, keys, digest=DIGEST, version="202612071200", minimum=None, undo=False, at=None):
    metadata.name(directory, keys["release"], keys["renewal"], digest, 1834, version, minimum, undo, at)


def check(directory):
    return metadata.check(URL, directory / "1.root.json", fetcher=Folder(directory))


def test_computers_find_the_release_that_is_named(published, keys):
    name(published, keys)
    assert check(published) == {"digest": DIGEST, "version": "202612071200", "minimum": "202612071200"}


def test_the_files_keep_their_names_and_versions_go_on(published, keys):
    name(published, keys)
    name(published, keys, version="202612141200")
    assert sorted(p.name for p in published.iterdir()) == ["1.root.json", "snapshot.json", "targets.json",
                                                            "timestamp.json"]
    assert [metadata.load(published / f"{role}.json", kind).signed.version for role, kind in
            (("targets", metadata.Targets), ("snapshot", metadata.Snapshot), ("timestamp", metadata.Timestamp))] == [2, 2, 2]


def test_a_release_must_be_newer_than_the_one_named(published, keys):
    name(published, keys, version="202612141200")
    with pytest.raises(ValueError, match="not newer"):
        name(published, keys, digest=OLDER, version="202612071200")


def test_naming_the_same_release_again_signs_it_again(published, keys):
    name(published, keys)
    name(published, keys)
    assert metadata.load(published / "targets.json", metadata.Targets).signed.version == 2
    assert check(published)["digest"] == DIGEST


def test_undo_names_the_release_before(published, keys):
    name(published, keys, digest=OLDER, version="202612071200")
    name(published, keys, version="202612141200")
    name(published, keys, digest=OLDER, version="202612071200", undo=True)
    assert check(published)["digest"] == OLDER


def test_undo_lowers_a_minimum_that_the_withdrawn_release_raised(published, keys):
    name(published, keys, digest=OLDER, version="202612071200")
    name(published, keys, version="202612141200", minimum="202612141200")
    name(published, keys, digest=OLDER, version="202612071200", undo=True)
    assert check(published)["minimum"] == "202612071200"


def test_the_minimum_stays_until_it_is_raised_and_never_passes_the_release(published, keys):
    name(published, keys, version="202612071200")
    name(published, keys, version="202612141200")
    assert check(published)["minimum"] == "202612071200"
    name(published, keys, version="202612211200", minimum="202612141200")
    assert check(published)["minimum"] == "202612141200"
    with pytest.raises(ValueError, match="newer than the release"):
        name(published, keys, version="202612281200", minimum="202701011200")


def test_refreshing_keeps_the_release_valid_for_days_more(published, keys):
    week_ago = metadata.now() - datetime.timedelta(days=8)
    name(published, keys, at=week_ago)
    with pytest.raises(exceptions.ExpiredMetadataError):
        check(published)
    metadata.refresh(published, keys["renewal"])
    assert check(published)["digest"] == DIGEST


def test_a_release_named_with_another_key_is_refused(published, keys):
    name(published, {**keys, "release": CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1")})
    with pytest.raises(exceptions.UnsignedMetadataError):
        check(published)


def test_a_changed_release_is_refused(published, keys):
    name(published, keys)
    path = published / "targets.json"
    path.write_text(path.read_text().replace("a" * 64, "c" * 64))
    with pytest.raises(exceptions.UnsignedMetadataError):
        check(published)


def test_a_mixed_set_while_files_are_replaced_is_refused(published, keys):
    name(published, keys)
    old_snapshot = (published / "snapshot.json").read_bytes()
    old_timestamp = (published / "timestamp.json").read_bytes()
    name(published, keys, version="202612141200")
    (published / "snapshot.json").write_bytes(old_snapshot)
    (published / "timestamp.json").write_bytes(old_timestamp)
    # The old snapshot names the old targets.json, which is gone.
    with pytest.raises(exceptions.RepositoryError):
        check(published)


def test_a_digest_must_be_sha256():
    with pytest.raises(ValueError, match="sha256"):
        metadata.name("/nonexistent", None, None, "md5:abc", 1, "202612071200")


def targets(directory):
    """The targets computers find, after checking the files as they do."""
    from tuf.ngclient import Updater

    with tempfile.TemporaryDirectory() as work:
        updater = Updater(work, URL, target_base_url=URL, fetcher=Folder(directory),
                          bootstrap=(directory / "1.root.json").read_bytes())
        updater.refresh()
        return {name: updater.get_targetinfo(name) for name in ("desktop:latest", "handover-k1.efi")}


def test_a_release_names_its_pcr_key_and_a_handover_the_key_it_moves_to(published, keys, tmp_path):
    image = tmp_path / "handover.efi"
    image.write_bytes(b"a handover image")
    metadata.handover(published, keys["release"], keys["renewal"], image, "k1", "k2")
    metadata.name(published, keys["release"], keys["renewal"], DIGEST, 1834, "202612071200", pcr_key="k2")
    found = targets(published)
    assert found["desktop:latest"].unrecognized_fields["custom"]["pcr_key"] == "k2"
    assert found["handover-k1.efi"].unrecognized_fields["custom"] == {"to": "k2"}
    assert found["handover-k1.efi"].length == len(b"a handover image")
    with pytest.raises(ValueError, match="another key"):
        metadata.handover(published, keys["release"], keys["renewal"], image, "k2", "k2")


def test_the_command_line_takes_undo_and_the_pcr_key_in_any_order(monkeypatch):
    calls = []
    monkeypatch.setattr(metadata, "signer", lambda pem: pem)
    monkeypatch.setattr(metadata.pathlib.Path, "read_bytes", lambda path: path.name)
    monkeypatch.setattr(metadata, "name", lambda *args, **kwargs: calls.append((args, kwargs)))
    metadata.main("name", "dir", "release.key", "renewal.key", DIGEST, "1834", "202612071200", "--pcr-key=k2",
                  "--undo")
    assert calls == [(("dir", "release.key", "renewal.key", DIGEST, "1834", "202612071200", None, True),
                      {"pcr_key": "k2"})]
    with pytest.raises(SystemExit):
        metadata.main("name", "dir", "release.key", "renewal.key", DIGEST, "1834", "202612071200", "--other")


def rotate(directory, signers, roots, release, renewal):
    return metadata.rotate(directory, signers, [key.public_key for key in roots], release.public_key,
                           renewal.public_key)


def test_a_second_root_key_is_trusted_through_the_next_root(published, keys):
    second = CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1")
    assert rotate(published, [keys["root"], second], [keys["root"], second], keys["release"], keys["renewal"]) \
        == (2, [])
    name(published, keys)
    assert check(published)["digest"] == DIGEST
    # Either root key alone signs the root after.
    assert rotate(published, [second], [second], keys["release"], keys["renewal"]) == (3, [])
    assert check(published)["digest"] == DIGEST


def test_a_root_that_the_current_root_keys_did_not_sign_is_refused(published, keys):
    other = CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1")
    with pytest.raises(exceptions.UnsignedMetadataError):
        rotate(published, [other], [other], keys["release"], keys["renewal"])
    with pytest.raises(exceptions.UnsignedMetadataError):
        rotate(published, [keys["root"]], [other], keys["release"], keys["renewal"])
    assert not (published / "2.root.json").exists()


def test_after_a_new_release_key_only_its_signature_names_a_release(published, keys):
    # The emergency brake: the leaked release key named a release; the root
    # keys trust a new one, which names the release before again.
    name(published, keys, version="202612071200")
    name(published, keys, digest=OLDER, version="202612141200")
    new = CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1")
    assert rotate(published, [keys["root"]], [keys["root"]], new, keys["renewal"]) == (2, ["targets"])
    with pytest.raises(exceptions.UnsignedMetadataError):
        check(published)
    metadata.name(published, new, keys["renewal"], DIGEST, 1834, "202612071200", undo=True)
    assert check(published)["digest"] == DIGEST
