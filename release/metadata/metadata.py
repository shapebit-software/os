"""The update metadata (README.md#update-metadata): The Update Framework's
signed files that name the release computers install, desktop:latest, by its
digest, with its version, the oldest release that may still run, and its PCR
key; and the handover images that move a disk from one PCR key to the next
(images/README.md#rotation), handover-KEY.efi, each naming the key it moves
to. The root
key signs root.json, offline; the release key signs targets.json, as a release
is promoted or undone; the renewal key signs snapshot.json and timestamp.json,
which expire within days, so that a computer notices when nobody re-signs
them, as when someone hides a newer release. Runs where python-tuf is
installed (release.py runs it in a container of METADATA_IMAGE); this file
knows only the files in a folder, not where they are published.

Usage: metadata.py root ROOT_KEY RELEASE_PUBLIC RENEWAL_PUBLIC DIR
           a new root.json, signed with ROOT_KEY, asking its passphrase, as 1.root.json in DIR
       metadata.py name DIR RELEASE_KEY RENEWAL_KEY DIGEST LENGTH VERSION [MINIMUM] [--undo] [--pcr-key=KEY]
           name a release in DIR's files and sign them; --undo allows an older one; KEY, its PCR key
       metadata.py handover DIR RELEASE_KEY RENEWAL_KEY FILE FROM TO
           name DIR's handover image FILE, from the PCR key FROM to TO, and sign the files
       metadata.py refresh DIR RENEWAL_KEY
           re-sign DIR's snapshot.json and timestamp.json, which expire
       metadata.py check URL ROOT
           fetch the files at URL and check them, as computers do, from ROOT; print the release"""

import datetime
import getpass
import json
import pathlib
import sys
import tempfile

from cryptography.hazmat.primitives import serialization
from securesystemslib.signer import CryptoSigner, SSlibKey
from tuf.api.metadata import MetaFile, Metadata, Root, Snapshot, TargetFile, Targets, Timestamp
from tuf.api.serialization.json import JSONSerializer
from tuf.ngclient import Updater

# The one target: the release that computers follow, named as its tag is.
TARGET = "desktop:latest"
# How long each file stays valid. The daily job re-signs snapshot and
# timestamp; root and targets are re-signed by a person and at each release.
EXPIRY = {"root": 365, "targets": 365, "snapshot": 7, "timestamp": 7}
SERIALIZER = JSONSerializer(compact=False)


def now():
    return datetime.datetime.now(datetime.UTC).replace(microsecond=0)


def expires(role, at):
    return at + datetime.timedelta(days=EXPIRY[role])


def public_key(pem):
    return SSlibKey.from_crypto(serialization.load_pem_public_key(pem))


def signer(pem, password=None):
    return CryptoSigner(serialization.load_pem_private_key(pem, password))


def new_root(root_public, release_public, renewal_public, at):
    """Root version 1: which key signs each file, one signature each. File
    names carry no versions (consistent_snapshot off), so that the published
    files keep fixed names; only root's do, as clients ask for N.root.json."""
    root = Root(expires=expires("root", at), consistent_snapshot=False)
    for role, key in (("root", root_public), ("targets", release_public),
                      ("snapshot", renewal_public), ("timestamp", renewal_public)):
        root.add_key(key, role)
    return Metadata(root)


def load(path, kind):
    metadata = Metadata.from_file(str(path))
    if not isinstance(metadata.signed, kind):
        raise ValueError(f"{path} is not {kind.type} metadata")
    return metadata


def release_of(targets):
    """The release that targets.json names: digest, version, minimum; None
    before the first."""
    target = targets.targets.get(TARGET)
    if target is None:
        return None
    custom = target.unrecognized_fields.get("custom", {})
    return {"digest": "sha256:" + target.hashes["sha256"], "length": target.length,
            "version": custom.get("version", ""), "minimum": custom.get("minimum", "")}


def newer(version, than):
    """Whether VERSION, such as 202612071200, comes after THAN."""
    return len(version) == len(than) and version > than if version.isdigit() and than.isdigit() else False


def name(directory, release_signer, renewal_signer, digest, length, version, minimum=None, undo=False, at=None,
         pcr_key=None):
    """Name the release DIGEST in DIRECTORY's files: targets.json, then
    snapshot.json and timestamp.json, each a version on, signed. A release
    must be newer than the one named, unless it is an undo, which goes back,
    or the same release again, as when a release is run again after a failure;
    MINIMUM, the oldest release that may still run, stays unless given, and
    is never above the release: an undo lowers it to the release it goes
    back to. PCR_KEY, the fingerprint of the key its PCR values are signed
    with, tells computers whether they need a handover first."""
    directory, at = pathlib.Path(directory), at or now()
    algorithm, _, hexdigest = digest.partition(":")
    if algorithm != "sha256" or len(hexdigest) != 64:
        raise ValueError(f"not a sha256 digest: {digest}")
    path = directory / "targets.json"
    targets = next_version(path, Targets, at)
    current = release_of(targets.signed)
    again = current and (current["digest"], current["version"]) == (digest, version)
    if current and not undo and not again and not newer(version, current["version"]):
        raise ValueError(f"{version} is not newer than the release named, {current['version']}")
    kept = (current and current["minimum"]) or version
    if not minimum:
        # An undo goes back below a minimum that the withdrawn release raised.
        minimum = version if undo and newer(kept, version) else kept
    if newer(minimum, version):
        raise ValueError(f"the minimum {minimum} is newer than the release {version}")
    custom = {"version": version, "minimum": minimum, **({"pcr_key": pcr_key} if pcr_key else {})}
    targets.signed.targets[TARGET] = TargetFile(int(length), {"sha256": hexdigest}, TARGET,
                                                unrecognized_fields={"custom": custom})
    sign(targets, release_signer, path)
    refresh(directory, renewal_signer, at)


def handover(directory, release_signer, renewal_signer, file, from_key, to_key, at=None):
    """Name the handover image FILE, in DIRECTORY as handover-FROM_KEY.efi,
    which moves a disk from the PCR key FROM_KEY to TO_KEY; computers walk
    them from their disk's key to the release's."""
    directory, at = pathlib.Path(directory), at or now()
    if from_key == to_key:
        raise ValueError("a handover moves to another key")
    target = TargetFile.from_file(f"handover-{from_key}.efi", str(file), ["sha256"])
    target.unrecognized_fields["custom"] = {"to": to_key}
    path = directory / "targets.json"
    targets = next_version(path, Targets, at)
    targets.signed.targets[target.path] = target
    sign(targets, release_signer, path)
    refresh(directory, renewal_signer, at)


def refresh(directory, renewal_signer, at=None):
    """snapshot.json, naming targets.json's version, and timestamp.json,
    naming snapshot's, each a version on, signed and valid for days again."""
    directory, at = pathlib.Path(directory), at or now()
    targets = load(directory / "targets.json", Targets)
    path = directory / "snapshot.json"
    snapshot = next_version(path, Snapshot, at)
    snapshot.signed.meta["targets.json"] = MetaFile(targets.signed.version)
    sign(snapshot, renewal_signer, path)
    path = directory / "timestamp.json"
    timestamp = next_version(path, Timestamp, at)
    timestamp.signed.snapshot_meta = MetaFile(snapshot.signed.version)
    sign(timestamp, renewal_signer, path)


def next_version(path, kind, at):
    """The metadata at PATH, a version on, or its first version; valid again
    for its time from AT."""
    if path.exists():
        metadata = load(path, kind)
        metadata.signed.version += 1
    else:
        metadata = Metadata(kind())
    metadata.signed.expires = expires(kind.type, at)
    return metadata


def sign(metadata, with_signer, path):
    metadata.signatures.clear()
    metadata.sign(with_signer)
    metadata.to_file(str(path), SERIALIZER)


def check(url, root, fetcher=None):
    """The release that the files at URL name, checked as computers check
    them: from ROOT, each signature, version and expiry; fails otherwise."""
    with tempfile.TemporaryDirectory() as work:
        updater = Updater(work, url.rstrip("/") + "/", fetcher=fetcher, bootstrap=pathlib.Path(root).read_bytes())
        updater.refresh()
        target = updater.get_targetinfo(TARGET)
        if target is None:
            raise ValueError(f"{url} names no {TARGET}")
        custom = target.unrecognized_fields.get("custom", {})
        return {"digest": "sha256:" + target.hashes["sha256"], "version": custom.get("version", ""),
                "minimum": custom.get("minimum", "")}


def main(command=None, *args):
    read = lambda path: pathlib.Path(path).read_bytes()  # noqa: E731
    if command == "root" and len(args) == 4:
        root_key, release_public, renewal_public, directory = args
        password = getpass.getpass(f"Passphrase of {root_key}: ").encode()
        root_signer = signer(read(root_key), password)
        metadata = new_root(root_signer.public_key, public_key(read(release_public)),
                            public_key(read(renewal_public)), now())
        sign(metadata, root_signer, pathlib.Path(directory) / "1.root.json")
    elif command == "name":
        rest = [arg for arg in args if not arg.startswith("--")]
        flags = [arg for arg in args if arg.startswith("--")]
        pcr_key = next((flag.split("=", 1)[1] for flag in flags if flag.startswith("--pcr-key=")), None)
        if len(rest) not in (6, 7) or any(flag != "--undo" and not flag.startswith("--pcr-key=") for flag in flags):
            sys.exit(__doc__)
        directory, release_key, renewal_key, digest, length, version, *minimum = rest
        name(directory, signer(read(release_key)), signer(read(renewal_key)), digest, length, version,
             minimum[0] if minimum else None, "--undo" in flags, pcr_key=pcr_key)
    elif command == "handover" and len(args) == 6:
        directory, release_key, renewal_key, file, from_key, to_key = args
        handover(directory, signer(read(release_key)), signer(read(renewal_key)), file, from_key, to_key)
    elif command == "refresh" and len(args) == 2:
        refresh(args[0], signer(read(args[1])))
    elif command == "check" and len(args) == 2:
        print(json.dumps(check(*args)))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(*sys.argv[1:])
