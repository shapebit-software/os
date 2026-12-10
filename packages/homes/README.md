# Homes

Each person's encrypted home, with systemd-homed: the package `shapebit-homes`.

Users are [systemd-homed](https://systemd.io/HOME_DIRECTORY/) homes. Each home
is a LUKS2-encrypted image, `/home/<user>.home` in `@people`, with Btrfs
inside, unlocked by its owner's password at login. The installer creates the
first owner, an administrator (`wheel`), directly on the installed disk.
systemd-homework leaves that Btrfs without SELinux labels, which keeps the
login screen out of the home; homed mounts it with `defcontext=` so it reads
as a home directory
([homed/selinux-labels.conf](homed/selinux-labels.conf)).

## Storage

The homes of the people signed in share the disk, and the computer keeps a
**reserve** that homes can't take, so it always has room for logs, apps, and
staging an update: what the system uses grows it, up to half of what the
system leaves ([home-sizes](sizes/home-sizes), as the installer sizes the
first home in [disks.rs](../installer/backend/disks.rs)).

A home can only be resized while it is open, so
[home-sizes](sizes/home-sizes) works with sign-in and sign-out:

- Signed in, each home gets an equal share of what the reserve and the other
  homes leave, and always 1 GiB beyond what it uses: at each sign-in, and
  every two minutes as the system and the homes fill the disk
  (`shapebit-home-sizes.timer`).
- Signing out, before the person's processes end, the home shrinks to what it
  uses ([user-sizes.conf](sizes/user-sizes.conf)). The next sign-in grows it
  back only to that, not to a size that others have since been given.
- Signed out, systemd-homed keeps the image at its minimum (its
  `auto-resize-mode`, `shrink-and-grow` for LUKS2 with Btrfs).

As the room the homes have left runs out, Settings warns: low below 16 GiB
or a tenth of what homes can have, critical below 8 GiB, and full when a home
has less than its 1 GiB to grow into (`home-sizes state`, which
[About](../about/README.md) reads).

systemd-homed's own sharing (`rebalance-weight`) isn't used: in systemd 262
it turns itself off after its first pass on a home, and a sign-in then grows
the home over the whole disk. Homes are made with it off.

## Recovery key

A home is encrypted with its owner's password, so a forgotten password loses
the home: no administrator can open it. Each person makes a **recovery key**
that opens their home in the password's place: Welcome offers it at their
first sign-in, Settings > Account makes a new one, which replaces the old,
and until they have one each sign-in reminds them
([account](../account/README.md)). Changing the password makes a new key
too, and the old one stops working. The administrator who adds a person never
sees their key.
