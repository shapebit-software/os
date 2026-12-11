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
| [images/desktop/](images/desktop/desktop.py) | The desktop, in order: a candidate pushed to `desktop/candidate` with its sources and SBOM, then its draft release, notes, and record; then `desktop:latest`, which computers update from: promote (name in the update metadata), undo, prune. |
| [metadata/](metadata/metadata.py) | The update metadata, which names the release computers install ([Update metadata](#update-metadata)): signing in a container with The Update Framework ([metadata.py](metadata/metadata.py)), publishing ([publish.py](metadata/publish.py)). |
| [images/medium.py](images/medium.py) | The installer medium: the desktop it carries, pushing it with its sources, the download server's files, pulling one for the tests. |
| [registry/](registry/registry.py) | What they share: the GHCR packages, the trust files, commands, skopeo copies, OCI artifacts of plain files, pushed and pulled with [ORAS](https://oras.land) from its pinned image, registry digests, GitHub's releases. |
| [keys.sh](keys.sh) | Makes the update metadata's keys once ([Signing](#signing)). |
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
   (`record.json`), which names the image, its sources and its SBOM by digest;
   only if the image ships the update metadata's root.
3. **Try.** A person reads the notes and can try the candidate on a real
   computer.
4. **Release.** A person starts Release, which copies what the record names,
   unchanged, to its version, moves `latest` to it, names it in the update
   metadata, which computers install from
   ([packages/updates](../packages/updates/README.md#update-metadata)), and
   publishes the notes. Promotion never re-signs boot files.
5. **Undo, if needed.** `latest` and the update metadata move back to the
   release before; the last one is marked **withdrawn**. Computers take the
   release before as their next update, drop the withdrawn one if it is
   staged, and no longer offer to go back to it. A withdrawn build can't be
   released again. Release's **Minimum** input raises the oldest release
   computers may go back to, as when one is unsafe.

One installer is built per release, monthly, from `latest`, tested in full,
and published after approval to
[download.shapebit.software](https://download.shapebit.software/shapebit-medium.img.xz).
An installer code fix needs a new release. For test changes, Medium can
[retest an existing artifact by digest](../testkit/README.md#in-ci).

Third-party software comes from Fedora (into the image), and from Flathub and
Fedora's Flatpaks (onto the computer); ShapeBit mirrors none of it.
ShapeBit's own apps, when there are any, will be published in a Flatpak
repository of its own, built with [AetherPak](https://github.com/aetherpak/actions).

## Signing

A release is named, as it is promoted, in the update metadata, signed with
its own keys; the boot files were signed when the build was sealed
([images](../images/README.md#keys)). The image itself carries no signature
of its own: computers install it by the digest that the metadata names, which
pins its content.

The update metadata's keys, ML-DSA-65, made by `make release-key`
([keys.sh](keys.sh)), each a file on the runner only while metadata.py signs
([test_workflows.py](../.github/test_workflows.py)):

- **The root keys**, `release-root.key` and `release-root-2.key`, each
  encrypted with a passphrase, sign only `root.json`, which says which keys
  sign the rest; either alone is enough, so that one lost key isn't the end
  of updates. They stay offline, apart from each other, with their
  passphrases kept apart too.
- **The release key**, the secret `RELEASE_KEY` of `release`, signs
  `targets.json`: the release that Promote and Undo name. If it leaks, its
  holder can name any image in `ghcr.io/shapebit-software/desktop`, which
  pushing there also takes, and it boots only if Secure Boot's key signed it.
- **The renewal key**, `RENEWAL_KEY`, in `release` and `update-metadata`, signs
  `snapshot.json` and `timestamp.json`, which say the
  metadata is current. If it leaks, its holder can keep computers on a
  release, never give them another.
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
go back to, and its PCR key, the label `software.shapebit.pcr-key`:
`{length, hashes: {sha256}, custom: {version, minimum, pcr_key}}`. Each
handover image, which moves disks from an old PCR key to the next
([images](../images/README.md#rotation)), is a target of its own,
`handover-KEY.efi`, an asset beside the files: `{length, hashes, custom: {to}}`.

| File | Signed by | Expires | Signed again by |
| --- | --- | --- | --- |
| `root.json` | The root key | 1 year | A person |
| `targets.json` | The release key | 1 year | Promote and Undo |
| `snapshot.json` | The renewal key | 7 days | The daily Update metadata workflow, Promote, Undo |
| `timestamp.json` | The renewal key | 7 days | The same |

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

1. `make release-key` creates missing keys in `KEYS_DIR`. For an existing
   setup, generate just the metadata keys with
   `KEYS_DIR=/absolute/path/to/new-metadata-keys release/keys.sh` (OpenSSL 3.5
   or later). Keep the boot signing keys in their existing directory.
2. Their secrets: `RELEASE_KEY` and `RENEWAL_KEY` in the environment
   `release`, and the same `RENEWAL_KEY` in `update-metadata`
   (`main` only, no reviewers), each the contents of its `.key` file.
3. `release/release.py metadata-root KEYS_DIR/release-root.key
   KEYS_DIR/release.pub KEYS_DIR/renewal.pub`, with `GH_REPO`, `GH_TOKEN`
   and `ENGINE`, signs the first root, makes the release `update-metadata`,
   and writes `packages/updates/updater/root.json`, to commit. Builds ship
   it; Candidate drafts no release without it, as computers without it
   could never update.

Before any installations, a repository that has published only its original
`1.root.json` can start over with ML-DSA-65. Back up
`packages/updates/updater/root.json` outside the checkout and move it out
of that path before step 3. The command reuses any root already there.
Check that the newly written root uses `ml-dsa-65/1` for every key, then
commit it and rebuild the candidate. Once releases are in use, follow the
root rotation procedure below.

### A new root

`root.json` expires after a year, and it is what replaces a key. `release/release.py
metadata-rotate KEYS_DIR`, with `GH_REPO`, `GH_TOKEN` and `ENGINE`, signs
the next one, `N.root.json`, trusting the root keys in `KEYS_DIR`
(`release-root*.pub`) and its `release.pub` and `renewal.pub`, with every
root key there, each asking its passphrase, and publishes it. Computers
take it only if a key of the root they trust signed it, and a key of the new
one: to drop a root key, remove its files from `KEYS_DIR` first; to add one,
put it there (`make release-key` makes `release-root-2.key` where it is
missing). The image keeps shipping the first root; computers walk from it.

A new release or renewal key signs nothing yet: computers refuse
`targets.json`, or the files that say the metadata is current, until the
next promote or undo (`RELEASE_KEY`), or refresh (`RENEWAL_KEY`), signs them
with the new key; replace the secret first.

## If a key leaks

Each key alone can't ship code that runs: a release must be named by the
release key and signed by the Secure Boot and PCR keys. Still, replace a
leaked key at once, then look for what else the leak reached (the GitHub
environment, the runner, the person's machine), and write down what
happened. Every step below is exercised by a test, the drill, so it is
known to work before it's needed.

| Leaked | Do | Computers | Drill |
| --- | --- | --- | --- |
| Release key (`RELEASE_KEY`), with its environment's `RENEWAL_KEY` | The emergency brake, below | Never stage the stranger, or drop it | [test_metadata.py](metadata/test_metadata.py) `test_after_a_new_release_key_only_its_signature_names_a_release` |
| Renewal key alone | New renewal key, `metadata-rotate`, `refresh` | Can be held on a release until the new root reaches them | The same, for snapshot and timestamp |
| A root key | `metadata-rotate` with the other root key, without the leaked one, and a new one | Stop trusting it at their next check | `test_a_second_root_key_is_trusted_through_the_next_root` |
| Secure Boot key (`RELEASE_SECUREBOOT_KEY`) | Issue a new one ([images](../images/README.md#rotation)); deny the leaked certificate with `mokutil --mokx` in a release, which each person confirms | Boot the next release without enrolling anything; the leaked key still boots until denied, but the TPM doesn't unlock the disk without the PCR key | The update test's `next2`, signed with a newly issued key |
| Secure Boot CA | A new CA, enrolled by each person ([images](../images/README.md#rotation)) | Ask the person to enroll it | None yet: before it is needed, a VM test |
| PCR key (`RELEASE_PCR_KEY`) | Rotate it with a handover ([images](../images/README.md#rotation)); the handover revokes it on every disk it moves | Move to the new key in one restart | [test_handover.py](../images/handover/test_handover.py), on an installed machine |
| A release too dangerous to start | Raise **Minimum** in Release: computers delete the releases below it ([packages/updates](../packages/updates/README.md#update-metadata)); to make sure a copied-back old image can't unlock disks, rotate the PCR key too | Delete it from the disk and the boot menu | [test_metadata.py](../packages/updates/tests/test_metadata.py) (update test) |

### Emergency brake

Computers stage the release that the metadata names as soon as they find
it. If it names a release that nobody released, someone has the
release key, and its environment's other secrets:

1. Make new release and renewal keys (move the old `release.key`,
   `renewal.key` and their `.pub` away, then `make release-key`), and
   replace the secrets `RELEASE_KEY` and `RENEWAL_KEY`.
2. `release/release.py metadata-rotate KEYS_DIR`: computers stop trusting
   the old keys.
3. Run Undo, which names the release before with the new key; every
   computer that hasn't started the stranger yet drops it at its next
   check. One that started it ran its code with full control: it needs
   reinstalling.
4. Look for what else the leak reached ([images](../images/README.md#keys)).

## Planned

Before anyone outside ShapeBit's test machines installs: back up the release
keys offline; require hardware security keys or passkeys in the GitHub
organization; protect `main` and require a reviewer to release; let updates
replace shim.

Before a public release: move the release keys to hardware-backed signing;
replace the Hyprland COPR ([packages/repositories](../packages/repositories/README.md));
get ShapeBit's own shim signed by Microsoft, including with the 2023
certificate; test on a range of real PCs.
