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
  boot ([guide](../../guide/Install.md)). [esp-shim](esp-shim) places shim on
  the medium and the installed disk; updates don't replace it yet.
- The UKI bundles the kernel, initramfs, command line, and TPM policy in one
  signed file, and pins the system's composefs digest: if the system on disk
  doesn't match, the boot stops, with no fallback. No unsigned kernel is on
  the EFI System Partition, which holds no secrets.
- The command line is machine-independent, as a UKI can't carry per-machine
  arguments: the root is found by its GPT type ([20-root.toml](kargs/20-root.toml)).
- The initrd holds only what starts ShapeBit from its own disk
  ([initrd.conf](initrd.conf)): no network boot, remote or virtual disks,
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
the units Fedora's initrd lacks ([nvpcr](nvpcr/module-setup.sh)).

So whatever changes the disk's keys happens in the initrd, where
[disk-keys](disk-keys/disk-keys) runs once the volume is open
([its dracut module](disk-keys/module-setup.sh)):

- It keeps the TPM slot bound to the PCR key and policy reference of the UKI
  that booted: a UKI with a new PCR key moves the disk to it. The new slot
  is enrolled and checked before the old one is wiped.
- It makes the recovery key an administrator asked for in Settings > About
  ([about](../about/README.md)), through [computer-key](computer-key/computer-key)
  and pkexec ([its polkit action](computer-key/computer-key.policy)): asked
  for there, made at the restart, checked, and kept in `/run`, which is
  memory, for Settings to show. The TPM unseals the disk for it, so a lost
  key can be replaced. The earlier keys still open the disk until the
  person says they have the new one; wiping them needs no unlock.

It never fails the boot: what it can't do waits for the next.

## Planned

- ShapeBit's own shim, signed by Microsoft, so PCs boot without enrolling a
  key; computers move to it by an update, with their TPM enrollment.
- A minimal signed recovery UKI, using the `@recovery` subvolume.
