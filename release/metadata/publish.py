"""The update metadata, published (README.md#update-metadata): the files of
the GitHub release update-metadata, which computers fetch through
updates.shapebit.software, a redirect to it. Each step downloads the files,
signs new ones in a container of IMAGE with metadata.py, uploads them,
targets first and timestamp last, and checks them through updates.shapebit.software
as computers do, from the root that the image ships. The release key, which
signs targets.json, and the renewal key, which signs snapshot.json and
timestamp.json, come from the environment, RELEASE_KEY and RENEWAL_KEY, and
are files only while metadata.py signs."""

import contextlib
import json
import os
import pathlib
import subprocess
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
TRUSTED_ROOT = ROOT / "packages/updates/updater/root.json"
IMAGE = "localhost/shapebit-metadata"
# The order they are uploaded in: a computer that fetches meanwhile finds an
# older timestamp, which names files it can still check, or a mixed set,
# which it refuses and fetches again at its next check.
SIGNED = ("targets.json", "snapshot.json", "timestamp.json")
KEYS = {"release": "RELEASE_KEY", "renewal": "RENEWAL_KEY"}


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
        done = subprocess.run([*engine(), "run", "--rm", "--user", f"{os.getuid()}:{os.getgid()}",
                               "-v", f"{RELEASE / 'metadata'}:/metadata:ro,z",
                               "-v", f"{TRUSTED_ROOT}:/files/root.json:ro,z", IMAGE,
                               "python3", "/metadata/metadata.py", "check", URL, "/files/root.json"],
                              text=True, stdout=subprocess.PIPE)
        if done.returncode == 0:
            release = json.loads(done.stdout)
            log(f"Computers find {release['version']} ({release['digest']}), minimum {release['minimum']}")
            return release
        if attempt == attempts:
            sys.exit(f"error: computers would not find a release at {URL}")
        time.sleep(delay)


def published():
    """Whether the release update-metadata exists."""
    return subprocess.run(["gh", "release", "view", TAG], capture_output=True).returncode == 0


def root(root_key, release_public, renewal_public):
    """The first root.json: signed with ROOT_KEY, which asks its passphrase,
    trusting the release and renewal keys; written for the image to ship, to
    commit, and published as 1.root.json in the release update-metadata,
    which this makes. Run again, it publishes the root it wrote, unchanged:
    a new root is version 2, signed by both roots."""
    with tempfile.TemporaryDirectory() as work:
        first = pathlib.Path(work) / "1.root.json"
        if TRUSTED_ROOT.exists():
            log(f"Publishing {TRUSTED_ROOT.relative_to(ROOT)}, which exists, unchanged")
            first.write_bytes(TRUSTED_ROOT.read_bytes())
        else:
            build_image()
            metadata(work, "root", f"/files/{pathlib.Path(root_key).name}",
                     f"/files/{pathlib.Path(release_public).name}", f"/files/{pathlib.Path(renewal_public).name}",
                     "/work", files=(root_key, release_public, renewal_public), interactive=sys.stdin.isatty())
            TRUSTED_ROOT.write_bytes(first.read_bytes())
        if published():
            upload(work, ["1.root.json"])
        else:
            run("gh", "release", "create", TAG, "--prerelease", "--latest=false", "--title", TITLE,
                "--notes", NOTES, first)
    log(f"Wrote {TRUSTED_ROOT.relative_to(ROOT)}: commit it")


def name(digest, length, version, minimum=None, undo=False, pcr_key=None):
    """Name the release DIGEST, of VERSION, signed with PCR_KEY, for computers
    to install."""
    build_image()
    with keys("release", "renewal") as paths, tempfile.TemporaryDirectory() as work:
        download(work)
        metadata(work, "name", "/work", "/files/release.key", "/files/renewal.key", digest, str(length), version,
                 *([minimum] if minimum else []), *(["--undo"] if undo else []),
                 *([f"--pcr-key={pcr_key}"] if pcr_key else []), files=(paths["release"], paths["renewal"]))
        upload(work, SIGNED)
    check()


def handover(file, from_key, to_key):
    """Publish the handover image FILE, from the PCR key FROM_KEY to TO_KEY
    (images/README.md#rotation): the image, then the files that name it."""
    build_image()
    with keys("release", "renewal") as paths, tempfile.TemporaryDirectory() as work:
        download(work)
        image = pathlib.Path(work) / f"handover-{from_key}.efi"
        image.write_bytes(pathlib.Path(file).read_bytes())
        metadata(work, "handover", "/work", "/files/release.key", "/files/renewal.key", f"/work/{image.name}",
                 from_key, to_key, files=(paths["release"], paths["renewal"]))
        upload(work, [image.name, *SIGNED])
    check()


def roots(work):
    """WORK's N.root.json files, oldest first."""
    return sorted(pathlib.Path(work).glob("*.root.json"), key=lambda path: int(path.name.split(".")[0]))


def rotate(keys_dir):
    """The next root.json, published: trusting each root key in KEYS_DIR
    (release-root*.pub), and its release.pub and renewal.pub, and signed with
    each root key there (release-root*.key), which ask their passphrases.
    The current root's keys and the new root's must be among them. Also the
    yearly renewal, as root.json expires. A new release or renewal key
    signs nothing yet: the next promote, undo or refresh signs with it."""
    keys_dir = pathlib.Path(keys_dir)
    publics, private = sorted(keys_dir.glob("release-root*.pub")), sorted(keys_dir.glob("release-root*.key"))
    if not publics or not private:
        sys.exit(f"error: no root keys in {keys_dir} (release-root*.pub, release-root*.key)")
    build_image()
    with tempfile.TemporaryDirectory() as work:
        download(work)
        before = roots(work)[-1]
        metadata(work, "rotate", "/work", *(f"/files/{path.name}" for path in publics),
                 "--release=/files/release.pub", "--renewal=/files/renewal.pub",
                 *(f"--sign=/files/{path.name}" for path in private),
                 files=(*publics, *private, keys_dir / "release.pub", keys_dir / "renewal.pub"),
                 interactive=sys.stdin.isatty())
        after = roots(work)[-1]
        upload(work, [after.name])
        keyids = lambda path: {role: set(value["keyids"]) for role, value in  # noqa: E731
                               json.loads(path.read_text())["signed"]["roles"].items() if role != "root"}
        changed = [role for role, ids in keyids(after).items() if keyids(before)[role] != ids]
    log(f"Published {after.name}")
    if changed:
        log(f"The keys of {', '.join(sorted(changed))} changed: computers refuse the files they signed until "
            "a promote, undo (RELEASE_KEY) or refresh (RENEWAL_KEY) signs them with the new keys")
    else:
        check()


def refresh():
    """snapshot.json and timestamp.json, re-signed, valid for days again:
    the daily job. Nothing to do before the first release is named."""
    build_image()
    with keys("renewal") as paths, tempfile.TemporaryDirectory() as work:
        download(work)
        if not (pathlib.Path(work) / "targets.json").exists():
            log("No release is named yet; nothing to refresh")
            return
        metadata(work, "refresh", "/work", "/files/renewal.key", files=(paths["renewal"],))
        upload(work, SIGNED[1:])
    check()
