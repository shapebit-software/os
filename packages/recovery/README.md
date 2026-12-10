# Recovery

What a computer that doesn't start offers: the recovery image, a boot entry
of its own, **ShapeBit Recovery**. The packages `shapebit-recovery`, its
menu and its boot entry, and `shapebit-recovery-image`, the image.

The image is a UKI signed with the Secure Boot key, built in the desktop's
image build from the installed system ([Containerfile](../../images/desktop/Containerfile)):
its initrd is the [menu](menu/recovery) and what opens the disk, from the
smallest recipe the handover image shares ([small-initrd.conf](../boot/initrd/small-initrd.conf)).
It never starts the system, and its PCR values carry no signature, so the
TPM never opens the disk in it: everything but starting the previous release
needs the recovery key.

| Choice | Needs | Does |
| --- | --- | --- |
| Start the previous release | Nothing | Sets systemd-boot's one-shot entry to the second of bootc's entries, and restarts; going back for good is Settings' |
| Open the disk | The recovery key | `cryptsetup open`, without the TPM2 token |
| Check the disk for errors | The key | `btrfs check --readonly` |
| Let the TPM open the disk again | The key | A new TPM2 slot, bound as the installer binds it, to the PCR key the image carries; replaces the old one, as after a firmware update; refused with Secure Boot off, as PCR 7 would then let unsigned code have the key |
| Open a shell | The key | Bash, with the disk open |

- What it did, with the disk open, is logged in the `@recovery` subvolume,
  `recovery.log`.
- [recovery-entry](entry/recovery-entry) keeps the image on the EFI System
  Partition as `EFI/Linux/recovery.efi`, a Type #2 entry, which sorts after
  the releases': the installer places it, and each start of a release that
  carries another replaces it ([its unit](entry/recovery-entry.service)). A
  release that never starts leaves the one before.
- Its SBAT names `shapebit-recovery` at generation 1, and the release's UKI
  `shapebit-uki`: once ShapeBit has its own shim, raising a generation
  revokes every older image.
- The menu is English only: the initrd has no catalogs.
