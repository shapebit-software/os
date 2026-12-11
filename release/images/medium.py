"""The installer medium (README.md#steps): the released OS that it carries,
the built medium and its sources pushed to medium, the files that the
download server publishes, and a published medium pulled for the tests."""

import json
import lzma
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

from registry import DESKTOP, MEDIA, VERSION_LABEL, copy, exists, image_label, log, push_sources, stdout_to_stderr
import outputs
import registry
import sources

MEDIUM_TYPE = "application/vnd.shapebit.medium.v1"
MEDIUM_FILE, RECORD_FILE = "shapebit-medium.img.xz", "shapebit-medium.img.json"
SOURCES_TAR = "shapebit-medium-sources.tar"


def latest(image_archive, sources_dir):
    """The released OS that a medium carries, pinned by digest so that a
    release meanwhile cannot change what is built; there is one medium per
    OS version. Its sources save downloading most of the medium's."""
    image = f"{DESKTOP}@{registry.registry_digest(f'{DESKTOP}:latest')}"
    version = image_label(image, VERSION_LABEL)
    if exists(f"{MEDIA}:{version}"):
        sys.exit(f"error: {MEDIA}:{version} exists: there is one medium per OS version; release a new one first")
    with stdout_to_stderr():
        pathlib.Path(image_archive).parent.mkdir(parents=True, exist_ok=True)
        copy(f"docker://{image}", f"oci-archive:{image_archive}")
        registry.pull(f"{DESKTOP}:{version}-sources", sources_dir)
    print(f"DESKTOP_IMAGE={image}\nVERSION={version}")


def push(version, medium_image, medium, os_sources):
    """A built medium, compressed, with its record, and its sources, to
    medium. The sources are those of everything on the medium: the
    installer's, and those of the OS it carries (OS_SOURCES), whose own
    published sources are pruned long before the medium is replaced
    (channel.prune). The record gets their tar's SHA-256, which the download
    server checks."""
    medium = pathlib.Path(medium)
    work = medium.parent / "medium-release"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir()
    sources.collect(medium_image, work / "sources", cache=os_sources)
    added = sources.add(work / "sources", os_sources)
    log(f"{len(added)} source RPMs of the OS it carries, beyond the installer's")
    sources.write_tar(work / "sources", work / SOURCES_TAR)
    record_path = medium.with_name(medium.name + ".json")
    record = json.loads(record_path.read_text()) | {"sources_sha256": outputs.sha256(work / SOURCES_TAR)}
    record_path.write_text(json.dumps(record, indent=2) + "\n")
    shutil.copyfile(record_path, work / RECORD_FILE)
    with open(work / MEDIUM_FILE, "wb") as out:
        subprocess.run(["xz", "-T0", "-c", medium], stdout=out, check=True)
    registry.push(f"{MEDIA}:{version}", MEDIUM_TYPE, f"ShapeBit medium {version}", [work / MEDIUM_FILE, work / RECORD_FILE])
    push_sources(work / "sources", f"{MEDIA}:{version}-sources", f"ShapeBit medium {version}: sources")


def version_digest(version):
    if not re.fullmatch(r"[0-9]+", version):
        sys.exit(f"error: invalid medium version: {version}")
    ref = f"{MEDIA}:{version}"
    if digest := registry.registry_digest(ref):
        return digest
    sys.exit(f"error: {ref} does not exist")


def pin(version):
    """Print the digest of a pushed medium for the jobs that test and publish it."""
    print(f"DIGEST={version_digest(version)}")


def files(ref, directory):
    """What the download server publishes, as it names them: the medium, its
    record, and its sources as the tar again, byte for byte, as the record says."""
    digest = version_digest(ref) if re.fullmatch(r"[0-9]+", ref) else ref
    if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
        sys.exit(f"error: invalid medium digest: {digest}")
    directory = pathlib.Path(directory)
    registry.pull(f"{MEDIA}@{digest}", directory)
    record = json.loads((directory / RECORD_FILE).read_text())
    version = record["version"]
    if version_digest(version) != digest:
        sys.exit(f"error: medium {version} no longer points to {digest}")
    with tempfile.TemporaryDirectory(dir=directory.parent) as work:
        registry.pull(f"{MEDIA}:{version}-sources", work)
        sources.write_tar(work, directory / SOURCES_TAR)
    if outputs.sha256(directory / SOURCES_TAR) != record["sources_sha256"]:
        sys.exit(f"error: {SOURCES_TAR} differs from the record")


def pull(ref, medium):
    """A published medium as MEDIUM, and its record as MEDIUM.json, checked
    against the record; then MEDIUM is what the machines test. The package is
    private: log in first with `skopeo login ghcr.io`."""
    medium = pathlib.Path(medium)
    medium.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=medium.parent) as work:
        work = pathlib.Path(work)
        registry.pull(ref, work / "files")
        if missing := {MEDIUM_FILE, RECORD_FILE} - {p.name for p in (work / "files").iterdir()}:
            sys.exit(f"error: {ref} has no {', '.join(sorted(missing))}")
        with lzma.open(work / "files" / MEDIUM_FILE) as source, open(medium, "wb") as out:
            shutil.copyfileobj(source, out, 1024 * 1024)
        record = json.loads((work / "files" / RECORD_FILE).read_text())
    if outputs.sha256(medium) != record["medium_sha256"]:
        sys.exit(f"error: {medium} differs from its record")
    medium.with_name(medium.name + ".json").write_text(json.dumps(record, indent=2) + "\n")
    log(f"Pulled medium {record['version']} from {ref}")
