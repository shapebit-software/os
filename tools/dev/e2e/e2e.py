"""The end-to-end tests (e2e/README.md): test the installer medium MEDIUM itself, whole,
as a person uses it, with isotovideo, openQA's test engine: enroll the key,
install, boot, sign in, and so on (main.pm). The medium is never written, and
its checksum is checked against its record first; the target disk and the TPM
are new. Results stay in RESULTS/<time>-release-FLOW; a module that fails
keeps its screenshots. It runs in the development image, with a network of
its own, as isotovideo's VNC server listens on every address. The tests are
openQA's test distribution in the repository's e2e/, which each run copies to
its pool, so the results keep what ran.

With `needle`, make a needle from a screenshot in a run's testresults: the
picture, and a JSON naming its tag and the areas that must match, in
e2e/needles/. Choose areas that show what the screen means, such as a heading,
and nothing that changes, such as the time. --click makes the middle of the
last area where assert_and_click clicks.

Usage: dev e2e install           everything from the medium (make test-e2e)
       dev e2e update ARCHIVE    install, then update to ARCHIVE's build, which the
                                 machine gets as an OCI layout, and test its desktop
       dev e2e needle SCREENSHOT TAG X Y WIDTH HEIGHT [X Y WIDTH HEIGHT]... [--click]
"""

import base64
import hashlib
import json
import os
import pathlib
import secrets
import shutil
import string
import subprocess
import sys

from testkit import machines

HERE = pathlib.Path(__file__).resolve().parent

# The tests: openQA's test distribution (e2e/README.md).
E2E = machines.ROOT / "e2e"

# Large enough, and sparse, that the installer leaves the whole reserve beside
# the home (packages/homes/README.md), as on a real computer.
DISK_SIZE = "256G"
# The port that vars.json forwards to the machine's SSH.
SSH_PORT = "2222"


def assemble(case):
    """openQA's test distribution, e2e/, copied to CASE."""
    shutil.copytree(E2E, case, dirs_exist_ok=True, ignore=shutil.ignore_patterns("__pycache__", "test_*.py"))


def run_vars(record, public_key, owner, medium_size, medium, pool, flow="install", update_digest=""):
    """The variables of a run, beside the fixed ones in vars.json. The sizes are
    in gigabytes, as `7G`; update needs the digest it moves to. The machine
    lives for this run, and so does its owner's password; vars.json, with it,
    stays with the results. Only letters and digits: the keys typed are the
    US layout's."""
    if flow not in ("install", "update") or (flow == "update") != bool(update_digest):
        raise ValueError(f"FLOW {flow!r} with UPDATE_DIGEST {update_digest!r}")
    credential = base64.b64encode(pathlib.Path(public_key).read_bytes()).decode()
    pool = pathlib.Path(pool)
    return json.loads((E2E / "vars.json").read_text()) | {
        "CASEDIR": str(pool / "case"),
        "PRODUCTDIR": str(pool / "case"),
        "NEEDLES_DIR": str(pool / "case" / "needles"),
        # The firmware of every test machine.
        "UEFI_PFLASH_CODE": machines.FIRMWARE_CODE,
        "UEFI_PFLASH_VARS": machines.FIRMWARE_VARS,
        "HDD_1": str(medium),
        "QEMUTPM_PATH_PREFIX": str(pool / "tpm"),
        "HDDSIZEGB_1": int(medium_size.removesuffix("G")),
        "HDDSIZEGB_2": int(DISK_SIZE.removesuffix("G")),
        "QEMU_APPEND": "global driver=cfi.pflash01,property=secure,value=on "
        f"-smbios type=11,value=io.systemd.credential.binary:ssh.authorized_keys.root={credential} "
        "-smbios type=11,value=io.systemd.credential:ssh.listen=22",
        "OWNER_NAME": owner,
        "OWNER_PASSWORD": "".join(secrets.choice(string.ascii_letters + string.digits) for _ in range(24)),
        "IMAGE_DIGEST": json.loads(pathlib.Path(record).read_text())["image_digest"],
        "FLOW": flow,
    } | ({"UPDATE_DIGEST": update_digest, "CANDIDATE": str(pool / "candidate")} if flow == "update" else {})


def passed(testresults):
    """isotovideo exits with 0 when a test module failed; its results say so."""
    modules = pathlib.Path(testresults).glob("result-*.json")
    results = [json.loads(module.read_text()).get("result") for module in modules]
    print(f"{len(results)} test modules: {results}")
    return bool(results) and all(result == "ok" for result in results)


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as file:
        while chunk := file.read(1024 * 1024):
            digest.update(chunk)
    return digest.hexdigest()


def needle(screenshot, tag, numbers, click=False):
    """Write the needle TAG from SCREENSHOT, with the areas NUMBERS, four each."""
    needles = E2E / "needles"
    areas = [{"xpos": x, "ypos": y, "width": width, "height": height, "type": "match"}
             for x, y, width, height in zip(*[map(int, numbers)] * 4)]
    if click:
        areas[-1]["click_point"] = {"xpos": areas[-1]["width"] // 2, "ypos": areas[-1]["height"] // 2}
    shutil.copyfile(screenshot, needles / f"{tag}.png")
    (needles / f"{tag}.json").write_text(json.dumps({"area": areas, "properties": [], "tags": [tag]}, indent=2) + "\n")


def main(argv):
    if argv[:1] == ["needle"]:
        args = [a for a in argv[1:] if a != "--click"]
        if len(args) < 6 or (len(args) - 2) % 4:
            sys.exit(__doc__)
        needle(args[0], args[1], args[2:], click="--click" in argv)
        return
    flow, archive = (argv[0], argv[1:]) if argv else (None, [])
    if (flow, len(archive)) not in (("install", 0), ("update", 1)):
        sys.exit(__doc__)
    medium = machines.path("MEDIUM")
    record = medium.with_name(medium.name + ".json")
    if not record.exists():
        sys.exit(f"error: {record} not found; build the medium with: sbd medium")
    if sha256(medium) != machines.recorded(medium, "medium_sha256"):
        sys.exit(f"error: {medium} differs from what was built")

    run = machines.new_run(f"release-{flow}")
    pool = run / "pool"
    (pool / "case").mkdir(parents=True)
    assemble(pool / "case")
    update_digest = ""
    if flow == "update":
        update_digest = machines.archive_digest(archive[0])
        # A layout, as the installer's payload is: skopeo flattens Docker's
        # nested index, which bootc cannot read in a layout.
        subprocess.run(["skopeo", "copy", "-q", "--preserve-digests", f"oci-archive:{archive[0]}",
                        f"oci:{pool}/candidate"], check=True)
    key = machines.ssh_key()
    owner = machines.setting("OWNER_NAME")
    values = run_vars(record, f"{key}.pub", owner, machines.setting("MEDIUM_SIZE"), medium, pool, flow, update_digest)
    (pool / "vars.json").write_text(json.dumps(values, indent=2) + "\n")

    # isotovideo works in its pool; its output also goes to the results.
    env = os.environ | {"LC_ALL": "C.UTF-8", "SSH_KEY": str(key), "SSH_PORT": SSH_PORT, "OWNER_NAME": owner,
                        "PYTHONPATH": str(machines.ROOT)}
    with open(run / "isotovideo.log", "w") as log, \
            subprocess.Popen(["isotovideo", "-d"], cwd=pool, env=env, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True, errors="replace") as engine:
        for line in engine.stdout:
            sys.stdout.write(line)
            log.write(line)
    # The machine's disks and the candidate are not results.
    for name in ("raid", "tpm1", "qemuscreenshot", "candidate"):
        shutil.rmtree(pool / name, ignore_errors=True)

    ok = passed(pool / "testresults") and engine.returncode == 0
    print(f"{'passed' if ok else 'failed'}: release-{flow} (results in {run})")
    sys.exit(not ok)
