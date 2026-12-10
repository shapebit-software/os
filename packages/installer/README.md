# ShapeBit installer

The installer of ShapeBit OS: a Qt Quick frontend and a privileged Rust backend
that erase one disk and install the system on it.

It runs from the installer medium, which the
[image](../../README.md) builds
(`make medium`) and tests (`make test-system`).

## How it works

```text
installer (UI, user "installer", under cage)
    │  D-Bus, system bus: interface/software.shapebit.Installer.xml
    ▼
installer-backend (root)  →  sfdisk, cryptsetup, bootc, systemd-cryptenroll, homectl
```

- The **UI** walks through eight steps: welcome and language, keyboard
  layout, network, time zone, account, disk and final confirmation,
  installation, and finish. It has no privileges.
- The **backend** validates the plan and runs the installation in six phases:
  `validating → preparing → creating-storage → installing-system →
  configuring → verifying`. The disk is untouched until `creating-storage`,
  and **Cancel** works until then.
- The owner password and the recovery key cross through one-shot channels
  that the backend creates (file descriptors passed over D-Bus), never inside
  D-Bus messages.
- A disk is identified by its WWN or serial number. The backend resolves that
  identity again when it accepts the plan, when the user confirms, and
  immediately before it erases the disk.

The backend installs only on a machine with UEFI, Secure Boot on with its
keys (not in Setup Mode), and a TPM 2.0 (`check_machine` in
[engine.rs](backend/engine.rs)), when it accepts the plan and again before it
erases the disk: PCR 7 records whether Secure Boot is on, and without it
anything could start and ask the TPM for the disk's key.

On the target disk the backend creates the [disk layout](#disk-layout). It
installs the system from the archive on
the medium with bootc, enrolls a recovery key and this machine's TPM2 (PCR 7
and signed PCR 11), and creates the first owner with systemd-homed directly on
the target. For that, it gives the installed system its machine ID and runs
the medium's systemd-homed on the target's home storage and state, so the
owner's record belongs to the installed system. Before it reports success, it
checks the result and unlocks the volume once with each key. The recovery key
is then shown once, as text and as a QR code ([qrcode.h](ui/qrcode.h)); each
person's home key is shown at their first sign-in instead
([account](../account/README.md)).

## Disk layout

```text
GPT
├── esp        EFI System Partition: shim, signed systemd-boot and UKIs; no secrets
└── shapebit   LUKS2, with the x86-64 root partition type, so systemd finds it
    └── Btrfs
        ├── @base      /sysroot: the composefs images, and each release's /etc
        ├── @machine   /var: this computer's state
        ├── @people    /var/home: the systemd-homed homes (packages/homes)
        └── @recovery  not mounted; reserved for recovery
```

Homes are in `@people`, not `@machine`, so that a reset can wipe the
computer's state and keep the homes. Each release keeps its own `/etc` and
carries local changes forward on update. The installer sizes the first
owner's home to leave the computer its reserve
([packages/homes](../homes/README.md)), and marks the machine ID
`uninitialized`, so the first boot generates it. The random key that opens the
volume during the installation never leaves memory.

## Medium

The medium is the installer image, built with the others in
[image](../../images/README.md#installer): the sealed OS, this
package, and the OS as its payload, on a disk that fits a USB drive sold as
8 GB.

## Development

In the development image (`make enter`, [development](../../tools/README.md)),
from the repository's root, build and test:

```sh
cmake -S packages/installer -B build/installer -G Ninja \
    -DQML_MODULE_PATHS="$PWD/packages/themes/qml-library;$PWD/packages/wallpaper/qml-library"
cmake --build build/installer
ctest --test-dir build/installer --output-on-failure
```

To try the UI without touching a disk, run the simulated backend, which fakes
disks and progress on the session bus:

```sh
build/installer/cargo/debug/installer-backend --simulate &
QML_XHR_ALLOW_FILE_READ=1 QML_IMPORT_PATH="$PWD/packages/themes/qml-library" build/installer/ui/installer --session
```

A first owner named `fail` makes the simulated installation fail, and the
Wi-Fi password `wrong` is refused.
`INSTALLER_SCREENSHOTS=<directory>` makes the UI test save a picture of each
page.

`installerctl` is a command-line client of the same D-Bus interface:

```sh
build/installer/cargo/debug/installerctl --session disks
```

To install for real, in a VM, use `make medium-vm` from the repository root.

## Layout

| Path         | Purpose                                                        |
| ------------ | -------------------------------------------------------------- |
| `interface/` | The D-Bus interface; the UI's proxy is generated from it. |
| `backend/`   | `installer-backend` (Rust, `Cargo.toml`): validation, secrets, installation steps. |
| `ui/`        | `installer`: the Qt Quick pages.                          |
| `installerctl.rs` | `installerctl` (Rust): command-line client for tests and debugging. |
| `units.preset` | Enables the units. Each program keeps its unit and supporting configuration beside its code. |
| `tests/` | CTest tests named `tst_*` (and `backend`, the Rust programs' own), and Python tests named `test_*.py`; the openQA installation scenarios are in the root's [e2e](../../e2e/tests/). |

## Not yet implemented

- Wi-Fi on a real machine: the backend reports no networks, so the network
  step offers none. Only the simulated backend lists and connects.
- The hostname. The locale, the keyboard layout (XKB, and the console keymap
  where kbd ships one for it), and the time zone are written to the installed
  system.
- Dead keys and Compose in the installer itself, with a chosen keyboard
  layout (see `ui/keyboard.h`).
- Labelling external disks, and refusing ambiguous multipath devices.
- Resuming after the backend restarts, and the durable
  installation-complete marker.
- A firmware boot entry for the installed system: it starts through the
  disk's fallback boot loader once the medium is removed.
