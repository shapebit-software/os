# Updates

os-update, its timer, who may run it, and the update metadata's root it trusts:
the package `shapebit-updates`.

`shapebit-os-update.timer` runs `os-update`
([os-update](updater/os-update)) soon after
boot and every 6 hours, except on metered connections; Settings' **Check
now** starts `shapebit-os-update@now.service`, which a polkit rule lets the person at
the computer start. It downloads and stages the release that the update
metadata names ([Update metadata](#update-metadata)), never restarts, and
writes its state for the shell to `/run/shapebit/os-update/status.json`.

Rules: an update never restarts the computer or ends a session; it is
installed at the next restart or shutdown, and the previous release stays
installed: Settings > Updates > **Go back** starts `shapebit-os-rollback.service`
(`os-update rollback`, `bootc rollback`), which asks for an administrator,
and which the metadata may refuse,
and the previous release starts at the next restart. The TPM unlocks the new release without
re-enrollment ([packages/boot](../boot/README.md)).

## Update metadata

On ShapeBit's image, os-update installs the release that the signed update
metadata names: the target `desktop:latest` at
`https://updates.shapebit.software/`
([release](../../release/README.md#update-metadata)), checked with The Update
Framework's client from the root that the image ships
(`/usr/share/shapebit/os-update/root.json`, from `updater/root.json`), then from the one
it keeps in `/var/lib/shapebit/os-update/metadata/`. Expired or failing metadata, or
no root, is the state `failed`, with the reason, until the next check. The
digest pins the image's content, so the image carries no signature of its
own; the installer's payload and the update test's registry come from the
machine itself.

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
  (`/var/lib/shapebit/os-update/versions.json`), from `/usr/lib/os-release` for the
  one that runs and from the target for the one it stages.
- A previous release that is known to be below the `minimum` is deleted,
  boot entry, boot image and storage (`bootc delete-deployment`, hidden in
  bootc 1.17), so that nobody starts it from the boot menu by mistake. It
  doesn't revoke it: a person at the computer could put its signed boot
  image back, and the TPM would unlock the disk for it. Only moving the disk
  to a new PCR key does that ([packages/boot](../boot/README.md#a-new-pcr-key)).
- Going back that is queued, by the person or for an Undo, is left to the
  restart.

On another image, such as a developer's registry, it follows the tag
(`bootc upgrade`). `/etc/shapebit/os-update.conf` (TOML:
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
