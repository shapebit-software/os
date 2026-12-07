"""The update metadata, published (README.md#update-metadata): the files of
the GitHub release update-metadata, which computers fetch through
updates.shapebit.software, a redirect to it. Each step downloads the files,
signs new ones in a container of IMAGE with metadata.py, uploads them,
targets first and timestamp last, and checks them through updates.shapebit.software
as computers do, from the root that the image ships. The targets and online
keys come from the environment, UPDATE_TARGETS_KEY and UPDATE_ONLINE_KEY, and
are files only while metadata.py signs."""

import contextlib
import json
import os
import pathlib
import sys
import tempfile
import time

from registry import RELEASE, ROOT, engine, log, run

URL = "https://updates.shapebit.software/"
TAG = "update-metadata"
TITLE = "Update metadata"
NOTES = ("The signed files that name the release computers install (release/README.md#update-metadata), "
         "fetched through https://updates.shapebit.software/. Not a release of ShapeBit.")
# What computers trust, as the image ships it: the first root.json, which
# metadata-root writes, to commit.
TRUSTED_ROOT = ROOT / "packages/updates/trust/root.json"
IMAGE = "localhost/shapebit-metadata"
# The order they are uploaded in: a computer that fetches meanwhile finds an
# older timestamp, which names files it can still check, or a mixed set,
# which it refuses and fetches again at its next check.
SIGNED = ("targets.json", "snapshot.json", "timestamp.json")
KEYS = {"targets": "UPDATE_TARGETS_KEY", "online": "UPDATE_ONLINE_KEY"}


def fedora_version():
    for line in (ROOT / "Makefile").read_text().splitlines():
        if line.startswith("FEDORA_VERSION") and "?=" in line:
            return os.environ.get("FEDORA_VERSION") or line.split("?=", 1)[1].strip()
    sys.exit("error: no FEDORA_VERSION in the Makefile")


def build_image():
    run(*engine(), "build", "-q", "-t", IMAGE, "--build-arg", f"FEDORA={fedora_version()}",
        "-f", RELEASE / "metadata/Containerfile", ROOT / "packages/repositories", capture=True)


def metadata(work, *args, files=(), interactive=False):
    """metadata.py ARGS in a container of IMAGE, with WORK as /work and each
    of FILES at /files/ under its own name, read-only."""
    mounts = ["-v", f"{RELEASE / 'metadata'}:/metadata:ro,z", "-v", f"{work}:/work:z"]
    for path in files:
        mounts += ["-v", f"{pathlib.Path(path).resolve()}:/files/{pathlib.Path(path).name}:ro,z"]
    return run(*engine(), "run", "--rm", *(["-it"] if interactive else []), "--network", "none",
               "--user", f"{os.getuid()}:{os.getgid()}", *mounts, IMAGE, "python3", "/metadata/metadata.py", *args)


@contextlib.contextmanager
def keys(*roles):
    """The keys of ROLES from the environment, as files in a private folder,
    removed after."""
    missing = [KEYS[role] for role in roles if not os.environ.get(KEYS[role])]
    if missing:
        sys.exit(f"error: {', '.join(missing)} not set")
    with tempfile.TemporaryDirectory() as directory:
        paths = {}
        for role in roles:
            path = pathlib.Path(directory) / f"{role}.key"
            path.touch(mode=0o600)
            path.write_text(os.environ[KEYS[role]].strip() + "\n")
            paths[role] = path
        yield paths


def download(work):
    """The published files into WORK; refuses if there are none, before
    metadata-root."""
    done = run("gh", "release", "download", TAG, "--pattern", "*.json", "--dir", work, check=False)
    if done.returncode != 0:
        sys.exit(f"error: no release {TAG}: make its root first (release.py metadata-root)")


def upload(work, names):
    for name in names:
        run("gh", "release", "upload", TAG, "--clobber", pathlib.Path(work) / name)


def check(attempts=3, delay=10):
    """The release that updates.shapebit.software names, checked as computers
    check it; a few attempts, as files that were just replaced can take
    moments to be served."""
    build_image()
    for attempt in range(1, attempts + 1):
        with tempfile.TemporaryDirectory() as work:
            done = run(*engine(), "run", "--rm", "--user", f"{os.getuid()}:{os.getgid()}",
                       "-v", f"{RELEASE / 'metadata'}:/metadata:ro,z",
                       "-v", f"{TRUSTED_ROOT}:/files/root.json:ro,z", IMAGE,
                       "python3", "/metadata/metadata.py", "check", URL, "/files/root.json",
                       capture=True, check=attempt == attempts)
        if done.returncode == 0:
            release = json.loads(done.stdout)
            log(f"Computers find {release['version']} ({release['digest']}), minimum {release['minimum']}")
            return release
        time.sleep(delay)


def root(root_key, targets_public, online_public):
    """The first root.json: signed with ROOT_KEY, which asks its passphrase,
    trusting the targets and online keys; written for the image to ship, to
    commit, and published as 1.root.json in the release update-metadata,
    which this makes."""
    if TRUSTED_ROOT.exists():
        sys.exit(f"error: {TRUSTED_ROOT} exists; a new root is version 2, signed by both roots")
    build_image()
    with tempfile.TemporaryDirectory() as work:
        metadata(work, "root", f"/files/{pathlib.Path(root_key).name}", f"/files/{pathlib.Path(targets_public).name}",
                 f"/files/{pathlib.Path(online_public).name}", "/work",
                 files=(root_key, targets_public, online_public), interactive=sys.stdin.isatty())
        first = pathlib.Path(work) / "1.root.json"
        TRUSTED_ROOT.write_bytes(first.read_bytes())
        if run("gh", "release", "view", TAG, check=False, capture=True).returncode == 0:
            upload(work, ["1.root.json"])
        else:
            run("gh", "release", "create", TAG, "--prerelease", "--latest=false", "--title", TITLE,
                "--notes", NOTES, first)
    log(f"Wrote {TRUSTED_ROOT.relative_to(ROOT)}: commit it")


def name(digest, length, version, minimum=None, undo=False):
    """Name the release DIGEST, of VERSION, for computers to install."""
    build_image()
    with keys("targets", "online") as paths, tempfile.TemporaryDirectory() as work:
        download(work)
        metadata(work, "name", "/work", "/files/targets.key", "/files/online.key", digest, str(length), version,
                 *([minimum] if minimum else []), *(["--undo"] if undo else []),
                 files=(paths["targets"], paths["online"]))
        upload(work, SIGNED)
    check()


def refresh():
    """snapshot.json and timestamp.json, re-signed, valid for days again:
    the daily job. Nothing to do before the first release is named."""
    build_image()
    with keys("online") as paths, tempfile.TemporaryDirectory() as work:
        download(work)
        if not (pathlib.Path(work) / "targets.json").exists():
            log("No release is named yet; nothing to refresh")
            return
        metadata(work, "refresh", "/work", "/files/online.key", files=(paths["online"],))
        upload(work, SIGNED[1:])
    check()
