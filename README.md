# ShapeBit OS

ShapeBit OS is an image-based Linux desktop operating system built on Fedora:
a [bootc](https://bootc-dev.github.io/bootc/) container built on Fedora bootc 45,
and the installer medium that installs it to a disk
([packages/installer](packages/installer/README.md#disk-layout)). The system starts
to a login screen, which opens the [desktop](packages/shell/).

## Setup

```bash
curl -fsSL https://shapebit.software/dev | bash
```

It installs, asking first, what the computer lacks, clones this repository to
`~/ShapeBit/os` (`bash -s -- FOLDER` for another), and installs the `sbd`
launcher, the VM devices' rule, and the development image. Then `sbd GOAL` is
`make GOAL`, such as `sbd check` or `sbd vm`: in the checkout it is run in, or
that one elsewhere; `sbd` alone lists the everyday goals
([tools](tools/README.md#getting-started)). In a checkout, `make setup` does
the same.

## Development

Every tool that works on ShapeBit, from lint and the unit tests to the image
builds and the VMs that check the built OS, is in
one development image, where `make` runs every target, after building it
([tools](tools/README.md)). Only the container engine runs
on the host, reached through its socket.

```sh
make check       # lint, validate, and the tests that need no image
make sync        # put a change into the running VM, or this computer on ShapeBit
make enter       # a shell in the development image
```

The website lives in its own repository,
[shapebit-software/website](https://github.com/shapebit-software/website).

## Requirements

A Linux x86-64 host with KVM, Python, Git, Make, and Docker or Podman:

```bash
sudo dnf install python3 git make podman      # Fedora
sudo apt install python3 git make docker.io   # Debian/Ubuntu
sudo pacman -S python git make docker         # Arch
```

The setup installs them, asking first, on these and on their derivatives.

One engine builds and runs every image. The default is `sudo podman`, because
building the installer medium needs root; the setup lets the developer reach
its service's socket ([tools](tools/README.md)). To use
Docker instead, set it once: `export ENGINE=docker` in the shell's profile, or
`ENGINE=docker` on a command.

## Usage

```bash
make check              # lint, validate, and the unit and integration tests: all that needs no image
make test               # the unit and integration tests
make test-system        # build, test the image, install with the installer, and test a clone of the installed machine
make test-system-update # the same install, then update a clone to a new build and roll back
make test-e2e           # the medium itself, through its UI, with openQA; after `make medium`
make medium-vm       # boot the installer medium in a window, to install by hand
make vm                 # boot build/vm/disk.raw in a window, its serial console on this terminal
make sync               # install this tree into the running VM, until it restarts (tools/README.md)
make ssh                # root shell in the running VM (from another terminal)
make clean              # remove build/, including the disks, keys, and recovery key
make clean STAGE=vm     # remove only the installed machine, build/vm/
make help               # all targets, with each test level's own
```

Settings are variables at the top of the [Makefile](Makefile), such as
`DESKTOP_IMAGE`, `IMAGE_VERSION`, `DISK_SIZE`, `MEDIUM_SIZE`, and `SSH_PORT`.

## Layout

The folders read as the way a build goes, from what ShapeBit is made of to
what people get, with what works on it beside:

```
packages/  ──▶  images/  ──▶  release/        guide/   for people who use ShapeBit
what it is      the images    to people
                    ▲
tools/  ────────────┘  what works on it: never installed, called by none of them
```

| Path         | What it is                                                            |
| ------------ | --------------------------------------------------------------------- |
| `third-party/` | Recipes of software that Fedora lacks, which ShapeBit builds and publishes in its own repository ([third-party](third-party/README.md)). |
| `packages/`  | What ShapeBit is made of: one standard Fedora package per folder, `shapebit-<folder>`, side by side, no folder grouping them ([packages](packages/README.md)). |
| `images/`    | How the packages become images, a folder each: `foundation`, `development`, `desktop`, `medium`, and `seal`, which signs them with the boot keys; each image's composition, a metapackage, says what it holds ([images](images/README.md)). |
| `release/`   | How a tested build reaches people: the steps of each image in `images/`, what they share, `registry/`, and `release.py`, the one command the workflows call; `sources/`, the source RPMs; `sbom/`, the SBOM; the update metadata ([release](release/README.md)). |
| `e2e/`       | The end-to-end tests: what a person does with the built medium, from installing on, in openQA's layout ([e2e](e2e/README.md)). |
| `testkit/`   | The library that every test runs with: the pytest plugin and its levels, the fixtures and fakes, the system tests' fixtures, and the machines that the OS is tested on ([testkit](testkit/README.md)). |
| `tools/`     | What works on ShapeBit, never installed: `dev`, one program whose commands `make` calls ([tools](tools/README.md)). |
| `guide/`     | The guide for people who use ShapeBit, published to the Wiki and the website. |
| `LICENSES/`  | The texts of the licenses that REUSE.toml gives the files ([REUSE](https://reuse.software)). |
| `.agents/`   | Skills for coding agents.                                             |
| `build/`     | Generated outputs (ignored by Git).                                   |

Each word names one thing: the **installer** is the app; the **medium** is the
image that carries it and the desktop it installs; the **desktop** is the image
computers run and update; the **foundation** is what ShapeBit's packages run on.

Dependencies go one way, down the line: `images/` reads `packages/`,
`release/` reads `images/`' outputs, and none of them calls `tools/`, which may
read anything. Software that Fedora lacks is an external package inside the
package that needs it, such as `packages/speech/third-party/sherpa-onnx/` (a
folder with a `sources` file), built and published in ShapeBit's own repository
([packages/repositories](packages/repositories/README.md)). Tests live with the
code they exercise, and their markers say their level
([testkit](testkit/README.md)); the end-to-end tests, which test the
whole medium, are together in `e2e/`. `PACKAGE=` names a package, a tool, or
`images`, `release`, `e2e`, or `testkit`, as in `make check PACKAGE=release`.

## Documentation

- [Guide](guide/Home.md), for people who use ShapeBit.
- [Images](images/README.md): how the images are built, sealed, and signed;
  [testkit](testkit/README.md): the tests, their levels, and the machines;
  [release](release/README.md): releases, sources, and the SBOM.
- [Tools](tools/README.md): how to work on ShapeBit.
- Each package's README in [`packages/`](packages/), where its code doesn't
  say it all: its goals, structure, and rules.

`guide/` is only for people who use ShapeBit. Developer documentation lives
beside the code it describes, and says only what the code and its comments
can't: the intent, the structure, and the rules.

## Project links

- [ShapeBit website](https://shapebit.software)
- [GitHub organization](https://github.com/shapebit-software)
- [Issue tracker](https://github.com/shapebit-software/os/issues)

## License

Copyright Marcin Syngajewski. ShapeBit's own files are under open licenses, by
kind of file; [REUSE.toml](REUSE.toml) says which file is under which, and
[LICENSES/](LICENSES) holds their texts ([REUSE](https://reuse.software)):

| Files | License |
| ----- | ------- |
| Programs, such as the shell, the system, and updates | GPL-3.0-or-later |
| Code that other programs embed, such as the QML module Colors | LGPL-3.0-or-later |
| Configuration and snippets that people copy: system settings, the compositor's configuration, the boot splash's theme, keys, the assistant's built-in skills | MIT |
| Documentation (`guide/`, READMEs) and artwork | CC-BY-SA-4.0 |
| Brand artwork: the logo and wordmark | [LicenseRef-Brand](LICENSES/LicenseRef-Brand.txt), no open license |

A new file of another kind gets an annotation in REUSE.toml; `make validate`
runs `reuse lint`, and each package's `License` must name the licenses of the
files it installs ([conformance](tools/dev/conformance/conformance.py)). The software ShapeBit includes
keeps its own licenses ([guide/License.md](guide/License.md)).
