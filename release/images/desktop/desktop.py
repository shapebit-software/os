"""The desktop's release (README.md#steps): a candidate, the built image, the
build that the update test moves on to, its sources, and its SBOM, pushed to
desktop/candidate, and, once its tests pass, its draft release, with notes,
packages, and a record that names each part by digest; then the channel
computers update from, desktop:latest: promote the draft's candidate to it, signed
with the release image key and checked as computers check it, and named in the
update metadata, which computers install from; undo the last release; and
prune what nobody may download any more."""

import contextlib
import json
import os
import pathlib
import sys
import tempfile

from registry import (CANDIDATES, DESKTOP, INSTALLED_KEY, REVISION_LABEL, TRUST, VERSION_LABEL, WITHDRAWN,
                      copy, engine, exists, image_label, log, push_sources, release_record, releases, run,
                      stdout_to_stderr)
import outputs
import publish
import registry
import sbom
import sources


def commits_since(revision):
    """The commits since REVISION, for the notes; all of them when there is no
    REVISION, as for a released image from before the revision label, or when it
    is no longer in the history, which started again on 2026-11-23."""
    if revision and run("git", "cat-file", "-e", f"{revision}^{{commit}}", check=False).returncode == 0:
        return run("git", "log", "--oneline", f"{revision}..HEAD", capture=True)
    return run("git", "log", "--oneline", "HEAD", capture=True)


def candidate_record(version, revision, digest, sources_digest, sbom_digest, trust):
    """What a candidate is, as the draft release keeps it and promote copies it:
    each part by digest, so that what was tested is what is released; and the
    contents of its TRUST files, which promote checks the signature with."""
    return {
        "version": version,
        "revision": revision,
        "image": f"{CANDIDATES}@{digest}",
        "sources": f"{CANDIDATES}@{sources_digest}",
        "sbom": f"{CANDIDATES}@{sbom_digest}" if sbom_digest else None,
        "trust": trust,
    }


def read_packages(text):
    """Each package's versions, from "name version" lines; a package such as
    the kernel can have several."""
    packages = {}
    for line in text.splitlines():
        name, version = line.split(" ", 1)
        packages.setdefault(name, set()).add(version)
    return packages


def package_changes(old, new):
    """One line per package that was added, removed, or changed version."""
    lines = []
    for name in sorted(old.keys() | new.keys()):
        before = ", ".join(sorted(old.get(name, ())))
        after = ", ".join(sorted(new.get(name, ())))
        if not before:
            lines.append(f"- Added `{name}` {after}")
        elif not after:
            lines.append(f"- Removed `{name}` {before}")
        elif before != after:
            lines.append(f"- Updated `{name}` {before} → {after}")
    return lines


def notes(digest, sources_ref, commit, commits, old_packages, new_packages, bootstrap=False):
    """A release's notes: what it is, and what changed since the latest release. GitHub's
    generated notes list pull requests, and most commits here have none."""
    changes = package_changes(read_packages(old_packages), read_packages(new_packages))
    return "\n".join([
        *(["**Bootstrap:** not tested by an update, as no installer existed; the Medium workflow tests it "
           "in full.", ""] if bootstrap else []),
        f"- Image digest: `{digest}`",
        f"- Sources: `{sources_ref}`",
        f"- Commit: `{commit}`",
        "",
        "## Commits since the latest release",
        "```",
        commits.strip() or "None",
        "```",
        "## Packages changed since the latest release",
        *(changes or ["None"]),
        "",
    ])  # fmt: skip


def candidate(version, image, image_archive, update_archive):
    """The image, the build that the update test moves on to, its sources, and
    its SBOM, to desktop/candidate. The digest is the one the tests compare with the
    booted system. Sources are collected now, while Fedora's repositories and
    the COPR still have them (sources/README.md). Only the digest goes
    to stdout, for GITHUB_OUTPUT."""
    with stdout_to_stderr():
        digest = push_candidate(version, image, image_archive, update_archive)
    print(f"digest={digest}")


def push_candidate(version, image, image_archive, update_archive):
    digest = outputs.image_digest(image_archive)
    copy(f"oci-archive:{image_archive}", f"docker://{CANDIDATES}:{version}")
    pushed = run("skopeo", "inspect", "--format", "{{.Digest}}", f"docker://{CANDIDATES}:{version}",
                 capture=True).strip()
    if pushed != digest:
        sys.exit(f"error: {CANDIDATES}:{version} is {pushed}, not the build's {digest}")
    copy(f"oci-archive:{update_archive}", f"docker://{CANDIDATES}:{version}-update")
    work = pathlib.Path(image_archive).parent
    latest = image_label(f"{DESKTOP}:latest", VERSION_LABEL) if exists(f"{DESKTOP}:latest") else ""
    names = sources.collect(image, work / "sources")
    if latest:
        before = registry.titles(f"{DESKTOP}:{latest}-sources") or set()
        new = [name for name in names if name not in before]
        log("\n  ".join([f"{len(new)} source RPMs new since {latest}:", *new]))
    push_sources(work / "sources", f"{CANDIDATES}:{version}-sources", f"ShapeBit {version}: sources")
    sbom.generate(image, work / "sbom")
    registry.push(f"{CANDIDATES}:{version}-sbom", sbom.TYPE, f"ShapeBit {version}: SBOM", [work / "sbom" / sbom.FILE])
    return digest


def draft(version, digest, bootstrap=False):
    """The draft release of a candidate whose tests passed, which promote
    releases: its notes, its packages, and its record. Only the latest
    candidate can be released, so only it keeps a draft."""
    def packages(ref):
        return "".join(sorted(run(*engine(), "run", "--rm", "--network", "none", "--entrypoint", "rpm", ref,
                                  "-qa", "--qf", "%{NAME} %{VERSION}-%{RELEASE}\n", capture=True).splitlines(True)))

    candidate_ref = f"{CANDIDATES}@{digest}"
    revision = image_label(candidate_ref, REVISION_LABEL)
    trust = {name: run(*engine(), "run", "--rm", "--network", "none", "--entrypoint", "cat", candidate_ref, path,
                       capture=True) for name, path in TRUST.items()}  # fmt: skip
    new = packages(candidate_ref)
    old, latest = "", None
    if exists(f"{DESKTOP}:latest"):
        old = packages(f"{DESKTOP}:latest")
        latest = image_label(f"{DESKTOP}:latest", REVISION_LABEL)
    commits = commits_since(latest)
    record = candidate_record(version, revision, digest, registry.registry_digest(f"{CANDIDATES}:{version}-sources"),
                              registry.registry_digest(f"{CANDIDATES}:{version}-sbom"), trust)
    text = notes(digest, f"{DESKTOP}:{version}-sources", revision, commits, old, new, bootstrap)
    with tempfile.TemporaryDirectory() as work:
        work = pathlib.Path(work)
        (work / "notes.md").write_text(text)
        (work / "packages.txt").write_text(new)
        (work / "record.json").write_text(json.dumps(record, indent=2) + "\n")
        for release in releases():
            if release["isDraft"]:
                run("gh", "release", "delete", release["tagName"], "--yes")
        run("gh", "release", "create", version, "--draft", "--target", revision, "--title", version,
            "--notes-file", work / "notes.md", work / "packages.txt", work / "record.json")
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a") as file:
            file.write(f"# Candidate {version}\n\n{text}")


def draft_version(releases):
    """The candidate to release: the newest draft. A release that was undone is
    no longer a draft, so it cannot go out again."""
    return max((r["tagName"] for r in releases if r["isDraft"]), default=None)


def latest_release(releases):
    return next((r["tagName"] for r in releases if r.get("isLatest")), None)


def previous_release(releases, version):
    """The release that latest goes back to from VERSION: the newest one before
    it that was not withdrawn."""
    return max((r["tagName"] for r in releases if not r["isDraft"] and r["tagName"] < version
                and not r["name"].endswith(WITHDRAWN)), default=None)


def signature_tag(digest):
    """Where a sigstore signature of the image DIGEST is, beside it, as
    use-sigstore-attachments puts it (packages/updates/trust/shapebit-os.yaml)."""
    return digest.replace(":", "-") + ".sig"


def to_delete(versions, keep_tags, children):
    """The versions of a GHCR package to delete: those without a tag to keep,
    unless a kept index refers to them, as GHCR lists an index's manifests as
    untagged versions. versions: [{"id", "name" (the digest), "tags"}];
    children: digest -> the digests that its manifest refers to. Refuses if a
    tag to keep is missing, so a mistake deletes nothing."""
    kept = {v["name"] for v in versions if set(v["tags"]) & set(keep_tags)}
    found = {tag for v in versions for tag in v["tags"]}
    missing = set(keep_tags) - found
    if missing:
        raise ValueError(f"no version has the tags {sorted(missing)}: refusing to delete anything")
    pending = list(kept)
    while pending:
        for child in children(pending.pop()):
            if child not in kept:
                kept.add(child)
                pending.append(child)
    return [v for v in versions if v["name"] not in kept]


def verification_policy(policy, public_key):
    """The policy that computers check updates with, with the key at public_key
    instead of where the image installs it."""
    text = json.dumps(policy)
    if INSTALLED_KEY not in text:
        raise ValueError(f"the policy has no key at {INSTALLED_KEY}")
    return json.loads(text.replace(INSTALLED_KEY, str(public_key)))


@contextlib.contextmanager
def trusted(trust, work):
    """The candidate's TRUST files in WORK: the policy, naming the key where it
    lies here, and registries.d; yields their paths."""
    work = pathlib.Path(work)
    key = work / "release-image.pub"
    key.write_text(trust["key"])
    (work / "registries.d").mkdir()
    (work / "registries.d" / pathlib.PurePosixPath(TRUST["registries"]).name).write_text(trust["registries"])
    policy = work / "policy.json"
    policy.write_text(json.dumps(verification_policy(json.loads(trust["policy"]), key)))
    yield policy, work / "registries.d"


def verify(ref, policy, registries_d, work):
    """Fail unless computers would accept REF: copy it as they do, with their
    POLICY, which requires the release image key's signature. The policy is
    checked before the copy; a layout cannot keep the signatures themselves."""
    run("skopeo", "--policy", policy, "--registries.d", registries_d, "copy", "-q", "--remove-signatures",
        f"docker://{ref}", f"oci:{work}/image")


def promote(key):
    """The draft's candidate, unchanged, as the release desktop:<version>, signed with
    KEY, then desktop:latest, which computers update from. The sources and the SBOM
    go first, so that they are public before the image is. Promotion never
    re-signs boot files: a development build can never become a release."""
    version = draft_version(releases())
    if not version:
        sys.exit("error: there is no draft release; run Candidate")
    record = release_record(version)
    if "trust" not in record:
        sys.exit("error: the draft has no trust files; run Candidate again")
    digest = record["image"].split("@", 1)[1]
    if not exists(record["image"]):
        sys.exit(f"error: {record['image']} no longer exists")
    copy(f"docker://{record['sources']}", f"docker://{DESKTOP}:{version}-sources")
    if record["sbom"]:
        copy(f"docker://{record['sbom']}", f"docker://{DESKTOP}:{version}-sbom")
    with (tempfile.TemporaryDirectory(dir=os.environ.get("RUNNER_TEMP")) as work,
          trusted(record["trust"], work) as (policy, registries_d),
          tempfile.NamedTemporaryFile(dir=work) as passphrase):
        copy(f"docker://{record['image']}", f"docker://{DESKTOP}:{version}",
             "--sign-by-sigstore-private-key", key, "--sign-passphrase-file", passphrase.name,
             "--registries.d", str(registries_d))
        verify(f"{DESKTOP}:{version}", policy, registries_d, work)
    released = run("skopeo", "inspect", "--format", "{{.Digest}}", f"docker://{DESKTOP}:{version}",
                   capture=True).strip()
    if released != digest:
        sys.exit(f"error: {DESKTOP}:{version} is {released}, not the tested {digest}")
    copy(f"docker://{DESKTOP}:{version}", f"docker://{DESKTOP}:latest")
    publish.name(digest, len(registry.manifest(f"{DESKTOP}@{digest}")), version, os.environ.get("MINIMUM"))
    run("gh", "release", "edit", version, "--draft=false", "--latest", "--target", record["revision"])
    log(f"Released {version} ({digest})")


def undo():
    """latest back to the release before it, which is marked withdrawn,
    and computers take it as their next update. Withdrawn first: until the
    previous release is the latest, a repeat of this still finds the withdrawn
    one, so running it again finishes the job."""
    known = releases()
    latest = latest_release(known)
    previous = previous_release(known, latest) if latest else None
    if not previous:
        sys.exit(f"error: {latest} has no earlier release to go back to")
    if not exists(f"{DESKTOP}:{previous}"):
        sys.exit(f"error: {DESKTOP}:{previous} no longer exists")
    title = json.loads(run("gh", "release", "view", latest, "--json", "name,body", capture=True))
    if not title["name"].endswith(WITHDRAWN):
        run("gh", "release", "edit", latest, "--title", latest + WITHDRAWN, "--notes",
            f"**Withdrawn:** installed systems went back to {previous}.\n\n{title['body']}")
    copy(f"docker://{DESKTOP}:{previous}", f"docker://{DESKTOP}:latest")
    digest = registry.registry_digest(f"{DESKTOP}:{previous}")
    publish.name(digest, len(registry.manifest(f"{DESKTOP}@{digest}")), previous, os.environ.get("MINIMUM"),
                 undo=True)
    run("gh", "release", "edit", previous, "--latest")


def prune(dry_run=False):
    """Every version of desktop but latest's and the release before it (Undo's
    target), each with its sources, SBOM and signature. Moving a tag deletes
    nothing, and a version stays downloadable by its digest until it is
    deleted. Deleting needs this repository's Admin role on the package;
    deleted versions can be restored for 30 days."""
    latest = image_label(f"{DESKTOP}:latest", VERSION_LABEL)
    previous = previous_release(releases(), latest)
    keep = ["latest"]
    for version in filter(None, (latest, previous)):
        if version == previous and not exists(f"{DESKTOP}:{version}"):
            continue
        keep += [version, f"{version}-sources"]
        # Releases from before SBOMs and signatures have none.
        for optional in (f"{version}-sbom", signature_tag(registry.registry_digest(f"{DESKTOP}:{version}"))):
            if exists(f"{DESKTOP}:{optional}"):
                keep.append(optional)
    _, org, package = DESKTOP.split("/", 2)
    path = f"/orgs/{org}/packages/container/{package.replace('/', '%2F')}/versions"
    lines = run("gh", "api", "--paginate", path, "--jq", ".[] | {id, name, tags: .metadata.container.tags}",
                capture=True)
    versions = [json.loads(line) for line in lines.splitlines()]

    def children(digest):
        manifest = json.loads(run("skopeo", "inspect", "--raw", f"docker://{DESKTOP}@{digest}", capture=True))
        return [m["digest"] for m in manifest.get("manifests", [])]

    for version in to_delete(versions, keep, children):
        log(f"{'Would delete' if dry_run else 'Deleting'} {version['name']} {version['tags'] or '(untagged)'}")
        if not dry_run:
            run("gh", "api", "-X", "DELETE", f"{path}/{version['id']}", capture=True)
