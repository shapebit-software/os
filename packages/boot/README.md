# Boot

How a computer starts ShapeBit with trust, and unlocks its disk: the package
`shapebit-boot`. The UKI itself is made by
[sealing](../../images/seal/Containerfile).

## Chain of trust

```text
UEFI Secure Boot → Fedora's shim (signed by Microsoft) → systemd-boot, signed by ShapeBit
  → the UKI, signed by ShapeBit → the sealed system
```

- PCs keep their manufacturer's Secure Boot keys. Shim trusts ShapeBit's key
  only after a person enrolls it, once per computer, at the installer's first
  boot ([guide](../../guide/Install.md)). [esp/esp-shim](esp/esp-shim) places shim on
  the medium and the installed disk; updates don't replace it yet.
- The UKI bundles the kernel, initramfs, command line, and TPM policy in one
  signed file, and pins the system's composefs digest: if the system on disk
  doesn't match, the boot stops, with no fallback. No unsigned kernel is on
  the EFI System Partition, which holds no secrets.
- The command line is machine-independent, as a UKI can't carry per-machine
  arguments: the root is found by its GPT type ([20-root.toml](kargs/20-root.toml)).
- The initrd holds only what starts ShapeBit from its own disk
  ([initrd/initrd.conf](initrd/initrd.conf)): no network boot, remote or virtual disks,
  LVM, RAID, Clevis, FIDO2, or smart cards, nor NVIDIA's drivers and their
  firmware, which the system loads later. That halves each UKI, of which the
  ESP holds up to three and the medium two.

## Unlocking the disk

The LUKS2 volume has two key slots:

| Slot | Unlocks |
| --- | --- |
| TPM2 | Every normal boot, without a prompt |
| Recovery key | When the TPM refuses; shown once by the installer, with its QR code, asked for by the splash |

The TPM slot is bound to **PCR 7** (the Secure Boot policy, a fixed value)
and to **PCR 11** values signed by the PCR key, so a new UKI signed with the
same key unlocks without re-enrollment. PCR 0, 2, and 14 aren't checked. The
TPM must never be the only way in: one hardware fault would lock the owner out
for good.

**Only the initrd unseals the key.** The UKI signs its PCR 11 values for the
initrd's boot phase alone, and again with the policy reference `initrd`,
which the slot requires (`--tpm2-public-key-policyref`): once the system
runs, PCR 11 has moved on, so not even root can ask the TPM for the key, nor
keep it past the hole that gave it root. The initrd never opens a shell, and
restarts the computer when it fails ([40-initrd.toml](kargs/40-initrd.toml)).
The same signature lets systemd initialize its NvPCRs in the initrd, with
the units Fedora's initrd lacks ([initrd/nvpcr-module.sh](initrd/nvpcr-module.sh)).

**Nothing from the ESP runs.** systemd-stub passes the initrd credentials and
extensions it finds on the ESP, which anyone with the computer in hand can
write, and systemd accepts a credential encrypted to the TPM, which needs
only the TPM's public key. PCR 12 and 13 measure them, but the TPM slot
isn't bound to those: a credential could name a unit to run in the initrd,
before the recovery key prompt, or reach the system. So the initrd's first
process, [esp-guard](esp/esp-guard), deletes them before systemd
starts; `systemd.import_credentials=no` would also drop the hypervisor's
(SMBIOS) credentials, which the test machines sign in with. Only signed UKI
add-ons are taken.

So whatever changes the disk's keys happens in the initrd, where
[disk-keys](disk-keys/disk-keys) runs once the volume is open
([its dracut module](disk-keys/module-setup.sh)):

- It keeps the TPM slot bound to the PCR key and policy reference that the
  UKI which booted carries ([A new PCR key](#a-new-pcr-key)). A new slot is
  enrolled and checked before the old one is wiped; slots of other keys go
  once the booted key's slot is shown to unlock.
- It lets the TPM open the disk again once the recovery key had to, as
  after a firmware update or a change to Secure Boot's keys changed PCR 7:
  when the booted key's slot doesn't unlock, it enrolls one for the
  computer as it is now, with the recovery key the person just typed, which
  systemd-cryptsetup keeps in the kernel keyring for minutes
  (`KeyringMode=shared`), checks it, and wipes the refused one. Never with
  Secure Boot off or in Setup Mode, where PCR 7 would let unsigned code have
  the key. It leaves `/run/shapebit/disk-keys/resealed`, and the session says, once,
  that the firmware or Secure Boot changed, in case nobody meant it
  ([TpmNotice.qml](../about/shell-extension/TpmNotice.qml)).
- It makes the recovery key an administrator asked for in Settings > About
  ([about](../about/README.md)), through [computer-key](computer-key/computer-key)
  and pkexec ([its polkit action](computer-key/computer-key.policy)): asked
  for there, made at the restart, checked, and kept in `/run`, which is
  memory, for Settings to show. The TPM unseals the disk for it, so a lost
  key can be replaced. The earlier keys still open the disk until the
  person says they have the new one; wiping them needs no unlock.

It never fails the boot: what it can't do waits for the next.

## A new PCR key

A release signed with a new PCR key can't unlock a disk whose TPM slot
trusts the old one, and only the initrd may move the slot. So the key moves
with a **handover image** ([images/handover](../../images/handover/Containerfile)):
a small UKI whose PCR 11 values are signed with the old key, and which
carries the new key's public half. Its initrd
([handover](handover/handover), with [its dracut module](handover/module-setup.sh))
unlocks the disk with the TPM, has disk-keys add a slot for the new key,
and restarts; it never starts a system and never asks for a key. The new
slot can't be checked there, as it needs the new key's signature: the old
one stays until the release, or the next handover, unlocks with the new.

```text
os-update stages a release with the new key → puts the handover images on the ESP
  → restart: handover-01 (old → new), handover-02, … → the release, unlocked by the TPM
```

- The update metadata names each release's PCR key, and one handover image
  per old key, `handover-KEY.efi`, which names the key it moves to
  ([release](../../release/README.md#update-metadata)). A computer that
  skipped releases walks them in order, up to four, in one restart.
- [os-update](../updates/updater/os-update) compares the release's key with
  the slot's, after staging it: it downloads the chain, checked by the
  metadata, to the ESP as `EFI/Linux/handover-NN.efi`, boot entries of
  their own (bootc refuses entries in `loader/entries` it didn't write),
  which sort after the release's; and sets systemd-boot's one-shot entry to
  the first. Each sets it to the next; the last leaves the default, the
  release. Once the slot trusts the release's key, os-update removes them.
- If the TPM refuses, as after a firmware change, the handover only
  restarts, and the release asks for the recovery key, as it would have.

## Planned

- ShapeBit's own shim, signed by Microsoft, so PCs boot without enrolling a
  key; computers move to it by an update, with their TPM enrollment.
- An Undo to a release with an earlier PCR key needs a handover back, from
  the new key to the old, which the new key's holder can make; and a
  rollback the person chooses (Settings) moves no key yet.
