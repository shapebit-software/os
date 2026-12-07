# Release

In the pipeline: from a tested build in `build/` (the sealed OS and the
medium), it makes releases on GHCR and GitHub; the workflows call it through
[release.py](release.py).

How a build reaches people: how it becomes a release, reaches computers, and
is undone, and what is published with it so that it can be trusted, its
licenses kept, and its contents known. The workflows are in
[.github/workflows](../.github/workflows/); each of their steps with GHCR and
GitHub's releases is a command of [release.py](release.py); what each decides
is tested beside its part. It needs only Python, skopeo, `gh`, and the engine, so
the jobs that only release run it on the runner, without the development image.

| Path | What it is |
| --- | --- |
| `release.py` | The command line that the workflows call; only that. |
| [images/desktop/](images/desktop/desktop.py) | The desktop, in order: a candidate pushed to `desktop/candidate` with its sources and SBOM, then its draft release, notes, and record; then `desktop:latest`, which computers update from: promote (sign, verify as computers do, name in the update metadata), undo, prune. |
| [metadata/](metadata/metadata.py) | The update metadata, which names the release computers install ([Update metadata](#update-metadata)): signing in a container with The Update Framework ([metadata.py](metadata/metadata.py)), publishing ([publish.py](metadata/publish.py)). |
| [images/medium.py](images/medium.py) | The installer medium: the desktop it carries, pushing it with its sources, the download server's files, pulling one for the tests. |
| [registry/](registry/registry.py) | What they share: the GHCR packages, the trust files, commands, skopeo copies, OCI artifacts of plain files, pushed and pulled with [ORAS](https://oras.land) from its pinned image, registry digests, GitHub's releases. |
| [keys.sh](keys.sh) | Makes the release keys once ([Signing](#signing)). |
| [sources/](sources/README.md) | The source RPMs of each build, which the licenses ask for. |
| [sbom/](sbom/README.md) | The software bill of materials of each build, for license reviews and security scanners. |

## Versions and channels

ShapeBit is a rolling release. A version is the time its build started, in
UTC, such as `202610301530`, recorded as `IMAGE_VERSION` in
`/usr/lib/os-release` and in the image label
`org.opencontainers.image.version`; local builds are `dev`. Installed systems
follow `ghcr.io/shapebit-software/desktop`, which the installer records, and
install the release that the update metadata names, by digest: the one
`latest` points to ([Update metadata](#update-metadata)).

| Package on GHCR | Visibility | Tags | Holds |
| --- | --- | --- | --- |
| `desktop` | Public | `latest`, `<version>`, `-sources`, `-sbom` | Released images only; computers update from `latest` |
| `desktop/candidate` | Private | `<version>`, `-sources`, `-update` | Images under test, and the build the update test moves on to |
| `medium` | Private | `<version>`, `-sources`, `latest` | Released installer media as OCI artifacts; `latest` is the one on the download site |
| `foundation` | Private | `<commit>`, `latest` | The foundation that CI builds on ([images](../images/README.md#foundation)) |
| `development` | Private | `<commit>`, `latest` | The development image that CI and developers work in |

The private packages give this repository's Actions write access (Package
settings > Manage Actions access). Each Release deletes the versions of `desktop`
other than `latest`'s and the one before, with their sources, SBOMs and
signatures (`release.py prune`).

## Steps

1. **Build.** Weekly or by hand, a fresh build picks up Fedora's updates and
   is signed with the release keys ([images](../images/README.md#keys)).
2. **Test** on the path installed computers take: the published installer
   installs `latest`, which updates to the candidate
   ([Testing](../README.md#testing)). Only a build that passes everything
   gets a draft release: its notes, its packages, and its record
   (`record.json`), which names the image, its sources and its SBOM by digest,
   and keeps the signature policy, key, and `registries.d` that the image ships.
3. **Try.** A person reads the notes and can try the candidate on a real
   computer.
4. **Release.** A person starts Release, which copies what the record names,
   unchanged, to its version, signs the image with the release image key,
   checks the signature as computers do, with the policy and key from the
   record, moves `latest` to it, names it in the update metadata, and
   publishes the notes. Computers accept updates only with that signature
   ([packages/updates](../packages/updates/README.md#signed-updates)).
   Promotion never re-signs boot files.
5. **Undo, if needed.** `latest` and the update metadata move back to the
   release before; the last one is marked **withdrawn**. Computers take the
   release before as their next update, drop the withdrawn one if it is
   staged, and no longer offer to go back to it. A withdrawn build can't be
   released again. Release's **Minimum** input raises the oldest release
   computers may go back to, as when one is unsafe.

One installer is built per release, monthly, from `latest`, tested in full,
and published after approval to
[download.shapebit.software](https://download.shapebit.software/shapebit-medium.img.xz).
To fix the installer, a new release comes first.

Third-party software comes from Fedora (into the image), and from Flathub and
Fedora's Flatpaks (onto the computer); ShapeBit mirrors none of it.
ShapeBit's own apps, when there are any, will be published in a Flatpak
repository of its own, built with [AetherPak](https://github.com/aetherpak/actions).

## Signing

A release is signed, as it is promoted, with its own key; the boot files were
signed when the build was sealed ([images](../images/README.md#keys)).

- **The release image key** (`release-image.key`, sigstore, made by
  `make release-key` with no passphrase, [keys.sh](keys.sh)) signs each release's image as the
  Release workflow promotes it; computers accept updates only with its
  signature ([packages/updates](../packages/updates/README.md#signed-updates)).
  It is the secret `RELEASE_IMAGE_KEY` of the environment **Release**, a file
  on the runner only while `release.py promote` runs
  ([test_workflows.py](../.github/test_workflows.py)); its public half,
  `packages/updates/trust/release-image.pub`, is committed, and every build trusts it.
  If it leaks, its holder can offer updates that computers accept, but only
  from `ghcr.io/shapebit-software/desktop`, and they boot only if Secure Boot's key
  signed them too. To replace it: release a build that trusts both keys,
  then one that trusts the new key only.
- **The update metadata's keys** (Ed25519, made by `make release-key`): the
  root key, `update-root.key`, encrypted with a passphrase, signs only
  `root.json`, which says which keys sign the rest; it stays offline, with
  its passphrase kept apart. The targets key, the secret `UPDATE_TARGETS_KEY`
  of **Release**, signs the release that Promote and Undo name. The online
  key, `UPDATE_ONLINE_KEY`, in **Release** and in **Update metadata**, signs
  `snapshot.json` and `timestamp.json`; if it leaks, its holder can keep
  computers on a release, never give them another. The release image key
  can't stand in: skopeo writes it in sigstore's format, which The Update
  Framework's library doesn't read.
- Promotion never re-signs boot files, so a development build can never become
  a release. Whoever can approve a release can ship code to every computer.

## Update metadata

Computers install the release that signed metadata names, checked with
[The Update Framework](https://theupdateframework.io) (TUF;
[packages/updates](../packages/updates/README.md#update-metadata)), not
whatever a tag points to: a registry, or whoever controls it, can't hand them
an older or another signed release, and an Undo reaches them even if they
staged the withdrawn one. One target, `desktop:latest`, names the release by
its manifest's digest, with its version and the oldest release computers may
go back to: `{length, hashes: {sha256}, custom: {version, minimum}}`.

| File | Signed by | Expires | Signed again by |
| --- | --- | --- | --- |
| `root.json` | The root key | 1 year | A person |
| `targets.json` | The targets key | 1 year | Promote and Undo |
| `snapshot.json` | The online key | 7 days | The daily Update metadata workflow, Promote, Undo |
| `timestamp.json` | The online key | 7 days | The same |

They are the assets of the GitHub release `update-metadata` (a pre-release,
never Latest), uploaded targets first and timestamp last, and checked after
as computers check them. Computers fetch them from
`https://updates.shapebit.software/`, which a Cloudflare redirect rule sends
on: the record `updates` is proxied (orange cloud; its address doesn't
matter, such as `AAAA 100::`), and a Redirect Rule for hostname
`updates.shapebit.software` sends a 302 to the dynamic URL
`concat("https://github.com/shapebit-software/os/releases/download/update-metadata", http.request.uri.path)`.
The address can then move without a new root. The update test serves its
own, signed with a test key
([test_metadata.py](../packages/updates/tests/test_metadata.py)).

Once, before the first Release that names a release:

1. `make release-key` makes the three keys in `KEYS_DIR`.
2. Their secrets: `UPDATE_TARGETS_KEY` and `UPDATE_ONLINE_KEY` in the
   environment **Release**, `UPDATE_ONLINE_KEY` in a new environment **Update
   metadata** (the contents of `update-*.key`).
3. `release/release.py metadata-root KEYS_DIR/update-root.key
   KEYS_DIR/update-targets.pub KEYS_DIR/update-online.pub`, with `GH_REPO`,
   `GH_TOKEN` and `ENGINE`, signs the first root, makes the release
   `update-metadata`, and writes `packages/updates/trust/root.json`, to
   commit: builds from then on ship it, and their os-update follows the
   metadata; until then it follows the tag.

A new root (version 2, signed by the old root key and the new one, to replace
a key or before a year runs out) isn't automated yet.

## Planned

Before anyone outside ShapeBit's test machines installs: back up the release
keys offline; require hardware security keys or passkeys in the GitHub
organization; protect `main` and require a reviewer to release; let updates
replace shim.

Before a public release: move the release keys to hardware-backed signing;
replace the Hyprland COPR ([packages/repositories](../packages/repositories/README.md));
get ShapeBit's own shim signed by Microsoft, including with the 2023
certificate; test on a range of real PCs.
