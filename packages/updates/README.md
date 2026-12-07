# Updates

os-update, its timer, who may run it, and which updates the system accepts:
the package `shapebit-updates`.

`os-update.timer` runs `os-update`
([os-update](updater/os-update)) soon after
boot and every 6 hours, except on metered connections; Settings' **Check
now** starts `os-update@now.service`, which a polkit rule lets the person at
the computer start. It downloads and stages the release that the update
metadata names ([Update metadata](#update-metadata)), never restarts, and
writes its state for the shell to `/run/os-update/status.json`.

Rules: an update never restarts the computer or ends a session; it is
installed at the next restart or shutdown, and the previous release stays
installed: Settings > Updates > **Go back** starts `os-rollback.service`
(`os-update rollback`, `bootc rollback`), which asks for an administrator,
and which the metadata may refuse,
and the previous release starts at the next restart. The TPM unlocks the new release without
re-enrollment ([packages/boot](../boot/README.md)).

## Signed updates

The system accepts an image from `ghcr.io/shapebit-software/desktop` only with a
sigstore signature by ShapeBit's release image key, whatever starts the
download: `policy.json`, which containers read from `/etc/containers/` before
containers-common's in `/usr` (there are no drop-ins), requires it, with the
key's public half, `release-image.pub`, installed as
`/usr/share/pki/containers/shapebit-os.pub`. The signatures are beside the
images in the registry (`shapebit-os.yaml`). The Release workflow signs each
release as it copies it to `desktop` ([release](../../release/README.md)); every
build trusts the release key, since only releases are ever on GHCR. Other
sources, such as the installer's payload and the local registry of the
update test, are not checked: their images come from the machine itself.

## Update metadata

On ShapeBit's image, os-update installs the release that the signed update
metadata names: the target `desktop:latest` at
`https://updates.shapebit.software/`
([release](../../release/README.md#update-metadata)), checked with The Update
Framework's client from the root that the image ships
(`/usr/share/os-update/root.json`, from `trust/root.json`), then from the one
it keeps in `/var/lib/os-update/metadata/`. Expired or failing metadata is
the state `failed`, with the reason, until the next check.

- It stages that release by digest (`bootc switch <image>@<digest>`), an
  older one after an Undo included; one that is the previous release starts
  next with `bootc rollback`.
- A staged release that the metadata no longer names is dropped: two
  `bootc rollback`s, the first discarding it and queuing the previous
  release, the second taking that back.
- Before staging, while nothing is staged, it removes the boot images (UKIs)
  on the ESP that no boot entry names: a dropped release leaves its own,
  about 290 MB each, and the 1 GiB ESP holds three, so that staging again
  failed (ENOSPC).
- **Go back** is offered and allowed only if the previous release is
  neither below the target's `minimum` nor newer than its version, which a
  withdrawn release is. os-update records each release's version by digest
  (`/var/lib/os-update/versions.json`), from `/usr/lib/os-release` for the
  one that runs and from the target for the one it stages.
- Going back that is queued, by the person or for an Undo, is left to the
  restart.

On another image, such as a developer's registry, or without a shipped root,
it follows the tag as before (`bootc upgrade`). `/etc/os-update.conf` (TOML:
`image`, `metadata`, `root`) changes all three, as the update test does.

## Planned: trial boot

A new release boots on trial, with two attempts, through systemd's Automatic
Boot Assessment, and is accepted once a health check passes and keeps passing
for a short time: it is the expected release, system storage is present,
critical services and the network stack run, and the login screen is usable;
no internet or login needed. A clear integrity failure rolls back at once;
otherwise the computer starts the previous release once the attempts run out.
A failed release isn't staged again until a newer one replaces it.

Blocked upstream: bootc's composefs backend doesn't add boot counters to its
entries yet (planned through `/etc/kernel/tries`), and Fedora 45's SELinux
policy doesn't let `systemd-bless-boot` (`init_t`) rename files on the ESP
(`dosfs_t`).
