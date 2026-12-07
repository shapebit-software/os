"""What every step of a release shares (README.md): the packages on GHCR,
the trust files that computers check updates with, running commands, copying
images with skopeo, OCI artifacts of plain files, which ORAS pushes and pulls
from its image, pinned by digest, registry digests, and GitHub's releases.
ENGINE runs containers of images."""

import contextlib
import hashlib
import json
import os
import pathlib
import shlex
import subprocess
import sys
import tempfile

RELEASE = pathlib.Path(__file__).resolve().parents[1]
ROOT = RELEASE.parent
# release/'s parts, which import each other by name, each in a folder of its
# own; and the build's own description of an image archive (images/build/outputs.py):
# the build comes before the release, so the release may read it, not the reverse.
PARTS = ("images", "images/desktop", "registry", "sources", "sbom", "metadata")
for path in (*(RELEASE / part for part in PARTS), ROOT / "images" / "build"):
    if str(path) not in sys.path:
        sys.path.insert(0, str(path))
import sources  # noqa: E402

# The packages on GHCR (README.md#versions-and-channels).
DESKTOP = "ghcr.io/shapebit-software/desktop"
CANDIDATES = f"{DESKTOP}/candidate"
MEDIA = "ghcr.io/shapebit-software/medium"
VERSION_LABEL = "org.opencontainers.image.version"
REVISION_LABEL = "org.opencontainers.image.revision"
WITHDRAWN = " (withdrawn)"
# What computers check updates with (packages/updates), as the candidate ships
# it: the policy, the release image key's public half, whose private half signs
# at promotion, and where signatures are. The draft keeps their contents, read
# from the candidate, so that promotion checks with what the tested image trusts.
INSTALLED_KEY = "/usr/share/pki/containers/shapebit-os.pub"
TRUST = {"policy": "/etc/containers/policy.json", "key": INSTALLED_KEY,
         "registries": "/usr/share/containers/registries.d/shapebit-os.yaml"}  # fmt: skip


def log(*args):
    print(*args, file=sys.stderr, flush=True)


def run(*args, capture=False, check=True):
    """A command; its output when CAPTURE."""
    done = subprocess.run(args, check=check, text=True, stdout=subprocess.PIPE if capture else sys.stderr)
    return done.stdout if capture else done


def engine():
    return shlex.split(os.environ["ENGINE"])


@contextlib.contextmanager
def stdout_to_stderr():
    """Everything that this process and its commands print goes to stderr, so
    that stdout carries only what a workflow reads, such as GITHUB_OUTPUT's lines."""
    sys.stdout.flush()
    saved = os.dup(1)
    os.dup2(2, 1)
    try:
        with contextlib.redirect_stdout(sys.stderr):
            yield
    finally:
        sys.stdout.flush()
        os.dup2(saved, 1)
        os.close(saved)


def copy(source, destination, *options):
    """An image or artifact, byte for byte, so its digest stays."""
    run("skopeo", "copy", "-q", "--preserve-digests", *options, source, destination)


def exists(ref):
    return registry_digest(ref) is not None


def image_label(ref, key):
    value = run("skopeo", "inspect", "--format", f'{{{{index .Labels "{key}"}}}}', f"docker://{ref}",
                capture=True).strip()
    return "" if value == "<no value>" else value


def os_releases(items):
    """The OS's releases among ITEMS, GitHub's releases: those tagged with a
    version, all digits (README.md#versions-and-channels). The external
    packages' releases, rpm-NAME-VERSION-RELEASE, live in the same list, and
    GitHub may mark one Latest while no OS release is."""
    return [item for item in items if item["tagName"].isdigit()]


def releases():
    return os_releases(json.loads(run("gh", "release", "list", "--limit", "1000", "--json",
                                      "tagName,name,isDraft,isLatest", capture=True)))


def release_record(version):
    with tempfile.TemporaryDirectory() as work:
        run("gh", "release", "download", version, "--pattern", "record.json", "--dir", work)
        return json.loads((pathlib.Path(work) / "record.json").read_text())


def push_sources(directory, ref, title):
    files = sorted(pathlib.Path(directory).glob("*.src.rpm"))
    if not files:
        sys.exit(f"error: no source RPMs in {directory}")
    push(ref, sources.TYPE, title, files)


ORAS_IMAGE = "ghcr.io/oras-project/oras:v1.3.6@sha256:9cfb578be975b762fd898b9d004243d8003aeb807a3e15b2ed212cdd1326c9eb"
TITLE = "org.opencontainers.image.title"


def auth_file():
    """The registry login that skopeo reads, in its order: REGISTRY_AUTH_FILE,
    containers' auth.json, then Docker's, which CI's `docker login` writes."""
    candidates = [os.environ.get("REGISTRY_AUTH_FILE"),
                  os.environ.get("XDG_RUNTIME_DIR") and f"{os.environ['XDG_RUNTIME_DIR']}/containers/auth.json",
                  pathlib.Path.home() / ".docker/config.json"]  # fmt: skip
    return next((pathlib.Path(c) for c in candidates if c and pathlib.Path(c).is_file()), None)


def oras(directory, *args):
    """The command that runs ORAS on DIRECTORY, its working directory, as this
    user, so that what it pulls is theirs."""
    command = [*shlex.split(os.environ["ENGINE"]), "run", "--rm", "--user", f"{os.getuid()}:{os.getgid()}",
               "-e", "HOME=/tmp", "-v", f"{pathlib.Path(directory).resolve()}:/work:z", "-w", "/work"]  # fmt: skip
    login = []
    if auth := auth_file():
        command += ["-v", f"{auth}:/auth.json:ro,z"]
        login = ["--registry-config", "/auth.json"]
    return [*command, ORAS_IMAGE, *args, *login]


def push(ref, artifact_type, title, files):
    """FILES, all in one directory, as an artifact at the registry REF."""
    paths = [pathlib.Path(f) for f in files]
    if len({p.parent.resolve() for p in paths}) != 1:
        raise ValueError("the files must be in one directory")
    names = sorted(p.name for p in paths)
    subprocess.run(oras(paths[0].parent, "push", ref, "--artifact-type", artifact_type,
                        "--annotation", f"{TITLE}={title}", *names), check=True)  # fmt: skip


def pull(ref, directory, attempts=3):
    """The files of the artifact at the registry REF, into DIRECTORY. A reset
    connection stops ORAS mid-file, which a medium's gigabytes meet on CI's
    runners, and ORAS doesn't retry it; it starts the file over."""
    directory = pathlib.Path(directory)
    directory.mkdir(parents=True, exist_ok=True)
    for attempt in range(1, attempts + 1):
        try:
            subprocess.run(oras(directory, "pull", ref, "--output", "."), check=True)
            return
        except subprocess.CalledProcessError:
            if attempt == attempts:
                raise
            print(f"Pulling {ref} failed; trying again ({attempt + 1} of {attempts})", file=sys.stderr)


def titles(ref):
    """The names of the files of the artifact at REF, from its manifest alone;
    None if it is missing."""
    done = subprocess.run(["skopeo", "inspect", "--raw", f"docker://{ref}"], capture_output=True, text=True)
    if done.returncode != 0:
        return None
    return {layer.get("annotations", {}).get(TITLE) for layer in json.loads(done.stdout).get("layers", [])}


def manifest(ref):
    """The manifest that REF names in a registry, as bytes; None if it is missing."""
    done = subprocess.run(["skopeo", "inspect", "--raw", f"docker://{ref}"], capture_output=True)
    return done.stdout if done.returncode == 0 else None


def registry_digest(ref):
    """The digest of what REF names in a registry: its manifest's SHA-256, for
    artifacts too, which `skopeo inspect` cannot read; None if it is missing."""
    raw = manifest(ref)
    return "sha256:" + hashlib.sha256(raw).hexdigest() if raw is not None else None
