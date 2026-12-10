"""The update metadata names the release (README.md#update-metadata): os-update
stages the one it names, by digest, drops a staged release it no longer
names, as after an Undo, and deletes a previous release below its minimum. Signed here with a test key, served from this host,
and trusted through /etc/shapebit/os-update.conf, which is removed after, so that
test_rollback.py follows the tag again. Runs after test_to_next.py, on the
next build."""

import datetime
import functools
import http.server
import json
import threading

import pytest

pytestmark = pytest.mark.system_update(when="after")
tuf = pytest.importorskip("tuf.api.metadata")
from securesystemslib.signer import CryptoSigner  # noqa: E402
from testkit import machines  # noqa: E402

TARGET = "desktop:latest"


@pytest.fixture(scope="module")
def metadata(tmp_path_factory, request, sh, setting, serve_build):
    """name(digest, version, minimum): sign metadata naming the release of DIGEST,
    one version on each time, served to the machine; os-update trusts it."""
    from tuf.api.metadata import Metadata, MetaFile, Root, Snapshot, TargetFile, Targets, Timestamp

    served, signer = tmp_path_factory.mktemp("metadata"), CryptoSigner.generate_mldsa(scheme="ml-dsa-65/1")
    expires = datetime.datetime.now(datetime.UTC).replace(microsecond=0) + datetime.timedelta(days=1)
    root = Root(expires=expires, consistent_snapshot=False)
    for role in ("root", "targets", "snapshot", "timestamp"):
        root.add_key(signer.public_key, role)

    def write(name, signed):
        signed = Metadata(signed)
        signed.sign(signer)
        signed.to_file(str(served / name))

    write("1.root.json", root)

    server = http.server.ThreadingHTTPServer(
        ("127.0.0.1", 0), functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(served)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    # The machine reaches this host as it reaches the update registry.
    ref = setting("DEV_UPDATE_REF")
    host, repository = ref.split("/", 1)[0].split(":")[0], ref.rsplit(":", 1)[0]
    serve_build(request.config.getoption("--next2"), "next2")
    sh("mkdir -p /var/lib/os-update-test /etc/shapebit && rm -rf /var/lib/shapebit/os-update/metadata")
    sh(f"cat >/var/lib/os-update-test/root.json <<'EOF'\n{(served / '1.root.json').read_text()}\nEOF")
    sh(f"""printf 'image = "%s"\\nmetadata = "%s"\\nroot = "%s"\\n' {repository} """
       f"http://{host}:{server.server_port}/ /var/lib/os-update-test/root.json >/etc/shapebit/os-update.conf")

    versions = iter(range(1, 100))

    def name(digest, version, minimum=""):
        n = next(versions)
        targets = Targets(version=n, expires=expires)
        targets.targets[TARGET] = TargetFile(
            1234, {"sha256": digest.split(":")[1]}, TARGET, {"custom": {"version": version, "minimum": minimum}})
        write("targets.json", targets)
        write("snapshot.json", Snapshot(version=n, expires=expires, meta={"targets.json": MetaFile(n)}))
        write("timestamp.json", Timestamp(version=n, expires=expires, snapshot_meta=MetaFile(n)))

    yield name
    sh("rm -rf /etc/shapebit/os-update.conf /var/lib/os-update-test /var/lib/shapebit/os-update/metadata /var/lib/shapebit/os-update/target.json")
    server.shutdown()


@pytest.fixture
def releases(sh):
    def read():
        status = json.loads(sh("bootc status --format=json"))["status"]
        return {name: (status.get(name) or {}).get("image", {}).get("imageDigest")
                for name in ("booted", "staged", "rollback")}

    return read


def test_os_update_stages_the_release_the_metadata_names(request, metadata, setting, check_for_update, releases):
    next2 = machines.archive_digest(request.config.getoption("--next2"))
    metadata(next2, setting("NEXT2_VERSION"))
    assert check_for_update() == f"ready {setting('NEXT2_VERSION')}"
    assert releases()["staged"] == next2


def test_a_staged_release_the_metadata_no_longer_names_is_dropped(metadata, setting, check_for_update, releases):
    before = releases()
    metadata(before["booted"], setting("NEXT_VERSION"))
    assert check_for_update() == "current "
    assert releases() == {**before, "staged": None}


def test_a_previous_release_below_the_minimum_is_deleted_with_its_boot_entry(metadata, setting, sh, check_for_update,
                                                                            releases):
    # The previous release is the installed build, which os-update ran on.
    booted = releases()["booted"]
    assert releases()["rollback"]
    metadata(booted, setting("NEXT_VERSION"), minimum=setting("NEXT_VERSION"))
    assert check_for_update() == "current "
    assert releases() == {"booted": booted, "staged": None, "rollback": None}
    assert not json.loads(sh("cat /run/shapebit/os-update/status.json"))["previous"]
    esp = "/run/os-update-test-esp"
    sh(f"mkdir -p {esp} && mount /dev/disk/by-partlabel/esp {esp}")
    try:
        assert len(sh(f"ls {esp}/loader/entries/*.conf").split()) == 1
        assert len(sh(f"ls {esp}/EFI/Linux/bootc/*.efi").split()) == 1
    finally:
        sh(f"umount {esp}")
