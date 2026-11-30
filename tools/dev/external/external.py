"""External packages: software that Fedora lacks, which ShapeBit builds and
publishes in its own repository (packages/repositories/README.md). Each is a
recipe, a folder with its spec and a `sources` file, inside the package that
needs it, such as packages/dictation/recognition/sherpa-onnx/.

Usage: dev external list [PACKAGE_FOLDER...]   the recipes
       dev external build NAME OUT             build NAME's RPMs offline into OUT (make rpm)
       dev external licenses [FOLDER...]       fail on a License not on Fedora's list (make validate)
       dev external changed BASE HEAD          print true when a recipe changed (the Third-party workflow)
       dev external publish                    release each version without a release (the workflow)
       dev external repository                 write the signed repository of every release (the workflow)"""

import json
import os
import pathlib
import shlex
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[3]
FEDORA = "registry.fedoraproject.org/fedora"


def recipes(packages):
    for package in sorted(packages):
        if not (package / f"{package.name}.spec").is_file():
            continue
        for dirname, folders, names in os.walk(package):
            folder = pathlib.Path(dirname)
            folders[:] = sorted(child for child in folders if not child.startswith(".")
                                and child not in {"build", "target", "__pycache__"})
            if folder == package:
                continue
            for name in sorted(names):
                if not name.endswith(".spec"):
                    continue
                if name != f"{folder.name}.spec" or not (folder / "sources").is_file():
                    raise ValueError(f"{folder / name}: expected {folder.name}.spec and sources together")
                yield folder
            if f"{folder.name}.spec" in names:
                folders.clear()


def resolve(request, found):
    candidate = pathlib.Path(request)
    selected = [folder for folder in found
                if candidate.resolve() == folder.resolve() or request == folder.name]
    if len(selected) != 1:
        paths = ", ".join(map(str, selected))
        raise ValueError(f"expected one recipe for {request!r}" + (f": {paths}" if paths else ""))
    return selected[0]

def changed(base, head):
    """Check both trees so moving or removing a recipe also triggers publishing."""
    if not base or not base.strip("0"):
        return True
    try:
        diff = subprocess.check_output(["git", "diff", "--name-only", "--no-renames", "-z", base, head])
        trees = [subprocess.check_output(["git", "ls-tree", "-r", "--name-only", "-z", ref, "--", "packages"])
                 for ref in (base, head)]
    except subprocess.CalledProcessError:
        return True

    owners = {p.parent for tree in trees for name in tree.decode().split("\0")
              if (p := pathlib.PurePosixPath(name)).suffix == ".spec" and len(p.parts) > 3}
    shared = {"Makefile", "images/build/rpmlint.toml", ".github/workflows/third-party.yml", "tools/dev/external/external.py"}
    for name in diff.decode().split("\0"):
        path = pathlib.PurePosixPath(name)
        if name in shared or path.is_relative_to("packages/repositories"):
            return True
        if any(path.is_relative_to(folder) for folder in owners):
            return True
    return False


def engine():
    return shlex.split(os.environ.get("ENGINE", "docker"))


def run(*args, **kwargs):
    return subprocess.run([str(a) for a in args], check=True, **kwargs)


def fedora_version():
    """The Makefile's FEDORA_VERSION, unless the environment sets it."""
    if "FEDORA_VERSION" in os.environ:
        return os.environ["FEDORA_VERSION"]
    for line in (ROOT / "Makefile").read_text().splitlines():
        if line.startswith("FEDORA_VERSION") and "?=" in line:
            return line.split("?=", 1)[1].strip()
    sys.exit("error: no FEDORA_VERSION in the Makefile")


# Sources and build dependencies, with the network. %generate_buildrequires
# lists more of them once the sources are unpacked (rpmbuild -br).
PREPARE = """
dnf -y -q install rpm-build rpmdevtools dnf-plugins-core rpmlint
mkdir -p ~/rpmbuild/SOURCES
cp -r /package/. ~/rpmbuild/SOURCES/
spectool -g -C ~/rpmbuild/SOURCES "/package/$1.spec"
(cd ~/rpmbuild/SOURCES && sha512sum --quiet -c /package/sources)
dnf -y -q builddep "/package/$1.spec"
rpmbuild -br "/package/$1.spec" || test $? -eq 11
shopt -s nullglob
for buildreqs in ~/rpmbuild/SRPMS/*.buildreqs.nosrc.rpm; do dnf -y -q builddep "$buildreqs"; done
rm -rf ~/rpmbuild/SRPMS ~/rpmbuild/BUILD
"""
# The build itself, without the network; rpmlint then checks the packages,
# with the findings that images/build/rpmlint.toml accepts.
BUILD = """
rpmbuild -ba "/package/$1.spec"
rpmlint --config /rpmlint.toml ~/rpmbuild/RPMS/*/*.rpm ~/rpmbuild/SRPMS/*.src.rpm
cp ~/rpmbuild/RPMS/*/*.rpm ~/rpmbuild/SRPMS/*.src.rpm /out/
chown "$OWNER" /out/*.rpm
"""


def build(recipe, out):
    """Build RECIPE in a Fedora container into OUT: its binary and source RPMs.
    Its Sources are downloaded first and checked against the `sources` file, in
    Fedora's format (`SHA512 (FILE) = HASH`); its own files, such as patches,
    go beside them."""
    recipe, out = pathlib.Path(recipe).resolve(), pathlib.Path(out).resolve()
    out.mkdir(parents=True, exist_ok=True)
    name = recipe.name
    container, prepared = f"rpm-build-{name}", f"localhost/rpm-build-{name}:prepared"
    quiet = {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
    subprocess.run([*engine(), "rm", "-f", container], **quiet)
    try:
        run(*engine(), "run", "--name", container, "-v", f"{recipe}:/package:ro,z",
            f"{FEDORA}:{fedora_version()}", "bash", "-euo", "pipefail", "-c", PREPARE, "prepare", name)
        run(*engine(), "commit", container, prepared, stdout=subprocess.DEVNULL)
        run(*engine(), "rm", container, stdout=subprocess.DEVNULL)
        run(*engine(), "run", "--rm", "--name", container, "--network", "none",
            "-v", f"{recipe}:/package:ro,z", "-v", f"{out}:/out:z",
            "-v", f"{ROOT / 'images/build/rpmlint.toml'}:/rpmlint.toml:ro,z",
            "-e", f"OWNER={os.getuid()}:{os.getgid()}", prepared,
            "bash", "-euo", "pipefail", "-c", BUILD, "build", name)
        run(*engine(), "rmi", prepared, stdout=subprocess.DEVNULL)
    finally:
        subprocess.run([*engine(), "rm", "-f", container], **quiet)
    for rpm in sorted(out.iterdir()):
        print(rpm)


def license_problems(folders):
    """The recipes in FOLDERS whose License is not on Fedora's list. ShapeBit's
    brand terms are not, so its own packages are left out."""
    problems = []
    for recipe in recipes([pathlib.Path(f) for f in folders] or (ROOT / "packages").iterdir()):
        spec = recipe / f"{recipe.name}.spec"
        license = subprocess.run(["rpmspec", "-q", "--srpm", "--qf", "%{LICENSE}", spec],
                                 capture_output=True, text=True, check=True).stdout
        if subprocess.run(["license-validate", license], capture_output=True).returncode:
            problems.append(f"error: {spec}: License is not on Fedora's list")
    return problems


def gh(*args, **kwargs):
    return subprocess.run(["gh", *args], **kwargs)


def publish():
    """Build and release each recipe's version that has no release yet, as
    rpm-NAME-VERSION-RELEASE, never "latest", so they stay apart from the OS's."""
    fedora = fedora_version()
    for recipe in recipes((ROOT / "packages").iterdir()):
        name = recipe.name
        # Expanded in Fedora, so that the dist tag matches the build.
        nvr = subprocess.run(
            [*engine(), "run", "--rm", "-v", f"{recipe.resolve()}:/package:ro", f"{FEDORA}:{fedora}", "bash", "-c",
             'dnf -q -y install rpm-build >/dev/null && rpmspec -q --srpm --qf "%{name}-%{version}-%{release}" "$1"',
             "--", f"/package/{name}.spec"], capture_output=True, text=True, check=True).stdout.strip()
        if gh("release", "view", f"rpm-{nvr}", capture_output=True).returncode == 0:
            print(f"rpm-{nvr} is released")
            continue
        out = ROOT / "build" / "rpms" / name
        build(recipe, out)
        gh("release", "create", f"rpm-{nvr}", *sorted(map(str, out.glob("*.rpm"))), "--latest=false",
           "--title", f"{nvr} (package)",
           "--notes", f"Built from {recipe.relative_to(ROOT)} at {os.environ.get('GITHUB_SHA', 'HEAD')}, for "
           "ShapeBit's package repository (packages/repositories/README.md).", check=True)


# Signs each repomd.xml; dnf checks the signature with the public key that the
# image trusts. Each Fedora version gets a binary and a source repository,
# fedora-VERSION-x86_64 and fedora-VERSION-source.
REPOSITORY = """
dnf -y -q install createrepo_c gnupg2 >/dev/null
export GNUPGHOME=$(mktemp -d)
gpg --batch --quiet --import <<<"$RPM_SIGNING_KEY"
# The private key must be the one whose public key the image trusts.
gpg --batch --quiet --import /third-party.asc
signing=$(gpg --with-colons --list-secret-keys | awk -F: '/^fpr/ {print $10; exit}')
trusted=$(gpg --with-colons --show-keys /third-party.asc | awk -F: '/^fpr/ {print $10; exit}')
test "$signing" = "$trusted" || { echo "error: RPM_SIGNING_KEY is not the key of RPM_PUBLIC_KEY" >&2; exit 1; }
rm -rf /site/fedora-* && mkdir -p /tmp/repos
shopt -s nullglob
for rpm in /packages/*/*.rpm; do
  tag=$(basename "$(dirname "$rpm")")
  version=$(rpm -qp --qf "%{RELEASE}" "$rpm" | grep -o "fc[0-9]*$" | tr -d fc)
  case $rpm in *.src.rpm) repo=fedora-$version-source ;; *) repo=fedora-$version-x86_64 ;; esac
  mkdir -p "/tmp/repos/$repo/$tag"
  cp "$rpm" "/tmp/repos/$repo/$tag/"
done
for repo in /tmp/repos/*/; do
  name=$(basename "$repo")
  mkdir -p "/site/$name"
  createrepo_c --quiet --baseurl "$RPM_RELEASES/" --outputdir "/site/$name" "$repo"
  gpg --batch --yes --detach-sign --armor "/site/$name/repodata/repomd.xml"
done
cp /third-party.asc /site/RPM-GPG-KEY
chown -R "$OWNER" /site
"""


def repository(site=ROOT / "build/rpms/pages/rpms"):
    """Write the dnf repository of every rpm-* release to SITE: repodata only,
    signed, for GitHub Pages; the RPMs stay release assets, at
    RPM_RELEASES/TAG/FILE. RPM_SIGNING_KEY is the armored private key."""
    for name in ("RPM_RELEASES", "RPM_PUBLIC_KEY", "RPM_SIGNING_KEY"):
        if name not in os.environ:
            sys.exit(f"error: {name} is not set")
    releases = ROOT / "build/rpms/releases"
    tags = gh("release", "list", "--limit", "1000", "--json", "tagName",
              capture_output=True, text=True, check=True).stdout
    for tag in (t["tagName"] for t in json.loads(tags) if t["tagName"].startswith("rpm-")):
        gh("release", "download", tag, "--pattern", "*.rpm", "--dir", str(releases / tag),
           check=True)
    site = pathlib.Path(site).resolve()
    site.mkdir(parents=True, exist_ok=True)
    key = pathlib.Path(os.environ["RPM_PUBLIC_KEY"]).resolve()
    run(*engine(), "run", "--rm", "-e", "RPM_SIGNING_KEY", "-e", f"RPM_RELEASES={os.environ['RPM_RELEASES']}",
        "-e", f"OWNER={os.getuid()}:{os.getgid()}", "-v", f"{releases}:/packages:ro,z", "-v", f"{site}:/site:z",
        "-v", f"{key}:/third-party.asc:ro,z", f"{FEDORA}:latest", "bash", "-euo", "pipefail", "-c", REPOSITORY)
    for repomd in sorted(site.rglob("repomd.xml")):
        print(repomd)


def main(argv):
    command, args = (argv[0], argv[1:]) if argv else (None, [])
    try:
        if command == "list":
            for recipe in recipes([pathlib.Path(a) for a in args] or (ROOT / "packages").iterdir()):
                print(recipe)
        elif command == "build" and len(args) == 2:
            build(resolve(args[0], list(recipes((ROOT / "packages").iterdir()))), args[1])
        elif command == "licenses":
            problems = license_problems(args)
            for problem in problems:
                print(problem, file=sys.stderr)
            sys.exit(bool(problems))
        elif command == "changed" and len(args) == 2:
            print("true" if changed(*args) else "false")
        elif command == "publish" and not args:
            publish()
        elif command == "repository" and not args:
            repository()
        else:
            sys.exit(__doc__)
    except ValueError as error:
        sys.exit(f"error: {error}")
