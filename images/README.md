# Images

In the pipeline: from `packages/`, it makes the foundation, the development
image, the sealed desktop, and the installer medium, in `build/`; `make
foundation`, `make development`, `make desktop`, and `make medium` call it,
locally and in CI.

How the images are built from the packages of [`packages/`](../packages/README.md):
a folder per image, each with its Containerfile, built with `packages/` as the
context, this folder as the context `images`, and [LICENSES](../LICENSES) as
`license-texts`. The images share one foundation, so the desktop and the tools
that work on it have the same packages:

```
fedora-bootc
  └─ foundation        what ShapeBit's packages run on (their specs' Requires)
       ├─ development  + the tools that work on ShapeBit
       └─ desktop      + ShapeBit's packages ─ seal ─▶ desktop
            └─ medium  + the installer and the desktop as its payload ─ seal ─▶ medium
```

| Path | What it is |
| --- | --- |
| [foundation/](foundation/) | The foundation: `build.sh` builds it, or takes the published one made from the same recipe, which `recipe.sh` prints; `requires.sh` lists what the specs require. |
| [development/](development/) | The development image: the foundation with its composition, `development.spec`, what dev and the tests run with; `build.sh` builds it, or takes the published one made from the same recipe. |
| [desktop/](desktop/) | The desktop: every package built and installed on the foundation; `owned.py` fails the build on a file under `/usr` that no package owns, or that differs from its package. |
| [medium/](medium/) | The installer medium: `write.sh` writes it to `build/medium.img`. |
| [handover/](handover/) | The handover image, which moves disks to a new PCR key: `build.sh` builds it ([Rotation](#rotation)). |
| [seal/](seal/) | Sealing: `seal.sh` builds a bootable image and seals it with its signed UKI, saved as an OCI archive; `keys.sh` makes the keys it signs with ([Keys](#keys)). |
| [build/](build/) | What every image's build shares: [rpms.sh](build/rpms.sh) builds ShapeBit's packages from their folders, with the rpmlint findings that are accepted ([rpmlint.toml](build/rpmlint.toml)); [outputs.py](build/outputs.py) says what an image archive is (its digest, its labels) and records a medium made from one, which the tests ([testkit](../testkit/README.md)) and [release/](../release/README.md) read. |

CI tags the sealed OS `desktop/candidate:<version>`; once its tests pass,
Release copies it, unchanged, to `desktop:<version>` and `desktop:latest`
([release](../release/README.md)). How the built OS is tested is in
[`testkit/`](../testkit/README.md); the development image's own scripts are
in [`tools/`](../tools/README.md). The commands are in the
[README](../README.md#usage) at the root.

## Foundation

[requires.sh](foundation/requires.sh) lists what the specs require;
the foundation installs it in one transaction, without weak dependencies, so
every package is there because a spec requires it. The OS and the development
image start from the same foundation (`FOUNDATION`), built by the same engine
(`ENGINE`).

- **Locally**, `make foundation` builds it, and the engine's cache keeps it
  until what the specs require changes.
- **In CI**, Candidate builds it without a cache, so a release gets Fedora's
  updates, and pushes it to `ghcr.io/shapebit-software/foundation`, tagged
  with the commit and as `latest`. Verification pulls `latest`, so its jobs
  don't install the packages again; it builds its own only when what the
  specs require changed.
- **The development image** is built on it in the same job, and pushed to
  the private `ghcr.io/shapebit-software/development`, tagged the same way,
  with a label of what it is made from: the foundation's recipe and the
  development image's own files. `make development` takes it
  (`DEVELOPMENT_CACHE`, which CI sets, as a developer with access may in
  `local.mk`) when those match, without building the foundation.

## Build

`make desktop` ([seal.sh](seal/seal.sh)) builds in two phases:

1. The [desktop's Containerfile](desktop/Containerfile) builds every package at the image's
   version and commit on the foundation, with every time in them the
   commit's, so a commit always gives the same packages; rpmlint checks them.
   [owned.py](desktop/owned.py) fails the build on a file under `/usr` that
   no RPM owns, or that differs from its RPM, compared with Fedora's bootc
   image. The image ships no AI model, and `generic-logos` replaces Fedora's,
   as Fedora's trademark guidelines ask.
2. [seal's Containerfile](seal/Containerfile) adds the signed UKI, whose
   command line pins the OS's composefs digest and which carries PCR 11
   values signed for the initrd alone
   ([packages/boot](../packages/boot/README.md#unlocking-the-disk)), with the
   keys of `SIGNING_KEY` ([Keys](#keys)). The same signature initializes
   systemd's NvPCRs, which nothing is bound to yet.

The result is `build/desktop.tar`.

## Installer

`make medium` builds the medium in the same two phases.
The [medium's Containerfile](medium/Containerfile) adds, to the sealed
OS (`IMAGE`), the installer as a package
([packages/installer](../packages/installer/README.md)) at the image's
version, with what it requires, such as the `cage` kiosk compositor that
shows it, and the same sealed OS, as an OCI layout, as the payload. Of the
OS, the medium keeps only the features it boots and installs with, and every
license text; the desktop and its apps go, so that it fits beside the
payload. Sealing then replaces the OS's UKI with the medium's own, whose
composefs digest covers all of it. So the Medium workflow builds from the
released `desktop:<version>` alone, and no unsealed image is kept anywhere.

[medium.sh](../images/medium/write.sh) writes the result to `build/medium.img`:
an EFI System Partition and one unencrypted, compressed Btrfs filesystem,
7 GiB in all, so that it fits a USB drive sold as 8 GB. The medium holds no
secrets. Its record, `build/medium.img.json` ([outputs.py](build/outputs.py) `medium`),
names the OS it installs: its version, which is also the installer's, and its
image digest. `make pull-medium` (`release/release.py pull-medium`) takes
a published one instead.

## Not yet implemented

- Trial boots with automatic rollback ([packages/updates](../packages/updates/README.md)).

## Keys

What makes a build ShapeBit's: the keys that sealing signs it with, how they
are kept, and how they are replaced; never the keys themselves. The key that
signs releases for updates is the release's
([release](../release/README.md#signing)).

A build is signed with two keys of `SIGNING_KEY`, so that each can be
replaced on its own, and the Secure Boot key is issued by a CA that stays
offline:

| Key | Signs | If it leaks |
| --- | --- | --- |
| Secure Boot CA (`*-secureboot-ca.key`, `.crt`, the MOK people enroll) | Only Secure Boot keys, never code | Its holder can issue keys that boot on every machine that enrolled it; nothing but the person at each machine can remove it. |
| Secure Boot (`*-secureboot.key`, `.crt`, issued by the CA) | systemd-boot and the UKI | Its holder can boot their code on every machine that enrolled the CA; without the PCR key, the TPM still refuses to unlock the disk. |
| PCR (`*-pcr.key`) | The expected PCR 11 values in each UKI | Alone, nothing boots. |

- **Development keys** (`dev-*`, "ShapeBit Development") are generated in
  `build/keys/` by [keys.sh](seal/keys.sh). The checks of pushes and pull requests
  use throwaway ones. They are trusted only by the developer's machines.
- **Release keys** ("ShapeBit") sign every candidate, so every release.
  `make release-key KEYS_DIR=<directory>` generates them once; builds never
  do. The CA's key is encrypted with a passphrase and never leaves
  `KEYS_DIR`; it is needed only to issue a new Secure Boot key. The Secure
  Boot key and certificate, with the CA's certificate, and the PCR key are
  the secrets `RELEASE_SECUREBOOT_KEY` and `RELEASE_PCR_KEY` of
  the GitHub environment **Signing**, used only by the build jobs of the
  Candidate and Medium workflows on `main`, and removed from the runner
  before tests run ([test_workflows.py](../.github/test_workflows.py)).
  Inside a build, only the steps that sign see them, as build secrets
  ([Signing](#signing)).
- The CA: people enroll its certificate, `enroll-this-key.cer` on the
  medium, so shim trusts every key it issues, and a new Secure Boot key
  needs no enrolling. shim measures the CA, not the key, into PCR 7, which
  the disk's TPM slot is bound to, so the disk unlocks after a new key too;
  the update test's `next2` build is signed with a newly issued key to
  check it (the Makefile's `RENEWED_KEYS`). Fedora's shim lets the kernel
  trust MOKs (`MokListTrustedRT`), and its kernel then trusts a CA that
  only issues certificates for kernel modules too (its `.machine` keyring).
  So the CA's key usage also names `digitalSignature`, which keeps it in the
  `.platform` keyring, against which no module is checked
  (`CONFIG_INTEGRITY_CA_MACHINE_KEYRING_MAX`); the CA signs nothing itself.
- All are RSA-2048, which shim and every TPM accept. Firmware and shim don't
  check certificate dates; replacing a key retires it.
- An installer enrolls the TPM with the PCR key of its own UKI, so an
  installer and the release it carries share the PCR key.

### Signing

The keys are build secrets that only signing stages mount: `signed` and
`recovery-uki` in the [desktop's Containerfile](desktop/Containerfile),
`uki` in [seal's](seal/Containerfile), and `handover` in the
[handover's](handover/Containerfile). Each is built on Fedora's base image,
the foundation's `software.shapebit.foundation.base`, with Fedora's
`sbsign`, `openssl` and `ukify`, and nothing of ShapeBit's: a package of the
build, or the image it makes, could carry code that reads a key, such as a
dracut module or a Python `sitecustomize`, so none of it runs while a key is
there. What they sign, systemd-boot and each UKI's kernel, initrd, stub,
os-release and command line, comes in as files from a stage without keys.
[test_signing.py](test_signing.py) checks that only such stages mount a
secret.

**Limit.** During those builds the keys are files on a GitHub-hosted runner,
which also builds the packages, in other steps. Next: sign in jobs that receive only
unsigned binaries, or through PKCS#11 from a KMS or HSM (`sbsign` and `ukify`
support it); it takes two rounds, because the signed systemd-boot is in
`/usr`, inside the digest that the UKI pins. The goal is an offline root key
that delegates to release, boot, PCR, and repository keys in hardware-backed
storage.


### Rotation

- *PCR key*: a handover image moves every disk from the old key to the new
  ([packages/boot](../packages/boot/README.md#a-new-pcr-key)); published
  before the first release signed with the new key, it reaches computers
  that skip releases too, in one update.
  1. `make rotate-pcr-key KEYS_DIR=<directory> SIGNING_KEY=release` keeps
     the key as `release-pcr-previous.key` and makes a new `release-pcr.key`
     ([keys.sh](seal/keys.sh)).
  2. `make handover` with the same variables builds the handover image,
     `build/handover.efi`, from the desktop ([handover/](handover/)), and
     prints the two keys' fingerprints.
  3. `release/release.py handover build/handover.efi FROM TO`, with
     `RELEASE_KEY`, `RENEWAL_KEY`, `GH_REPO` and `GH_TOKEN`, publishes it in
     the update metadata ([release](../release/README.md#update-metadata)).
  4. Replace the secret `RELEASE_PCR_KEY` with the new key; the next
     candidate is signed with it, and its label `software.shapebit.pcr-key`
     carries its fingerprint, which promotion names in the metadata.
  5. Destroy `release-pcr-previous.key`. The handover stays published, for
     computers that update later.
- *Secure Boot key*: `make renew-secureboot-key KEYS_DIR=<directory>
  SIGNING_KEY=release`, with the CA's passphrase, keeps the key as
  `release-secureboot-previous.*` and issues a new one
  ([keys.sh](seal/keys.sh)). Replace the secret `RELEASE_SECUREBOOT_KEY`;
  the next candidate is signed with the new key, and computers start it
  without enrolling anything. Keep the previous certificate until it is
  denied (below), then remove it.
- *Secure Boot CA*: release a build, still signed with the old key, that
  queues the new CA's certificate with `mokutil --import`, which the person
  confirms at the next boot. The same release must enroll a TPM slot for the
  new PCR 7 value (predicted with `systemd-pcrlock`), since shim measures the
  CA into PCR 7. Then sign with a key of the new CA and queue removal of the
  old one (`mokutil --delete`).
- *After a Secure Boot key leak*: issue a new key, as above, and add the
  leaked certificate to shim's deny list (`mokutil --mokx --import`), which
  each person confirms at the machine: nobody can revoke it remotely. Until
  then, the leaked key still boots, though without the PCR key the TPM
  refuses to unlock the disk. A CA leak is worse: the new CA has to be
  enrolled everywhere, as above. This is why the CA stays offline, the keys
  stay off runners as much as possible, and all have an offline backup.
