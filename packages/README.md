# Packages

Each feature has a top-level directory for its `shapebit-<folder>` package.
The [image compositions](../images/README.md) say which packages each image
holds.

How the computer works, from power-on to apps, and the packages of each part:

| Part | Packages |
| --- | --- |
| Starting | [boot](boot/README.md) (the boot chain), [splash](splash/), [identity](identity/) (os-release) |
| The system | [repositories](repositories/README.md), [homes](homes/) (encrypted homes), [network](network/), [sound](sound/README.md), [speech](speech/README.md), [devices](devices/README.md), [updates](updates/README.md), [licenses](licenses/README.md) |
| Its look | [themes](themes/README.md), [fonts](fonts/) |
| Signing in and the session | [login](login/), [windows](windows/README.md) (the compositor), [portal](portal/), [lock](lock/README.md), [account](account/README.md), [clipboard](clipboard/README.md) |
| The desktop | [shell](shell/README.md), the frame, and its extensions: [accessibility](accessibility/README.md), [apps](apps/README.md), [assistant](assistant/README.md), [capture](capture/), [clock](clock/README.md), [dictation](dictation/README.md), [downloads](downloads/README.md), [extras](extras/), [language](language/README.md), [notifications](notifications/README.md), [tray](tray/README.md), [wallpaper](wallpaper/README.md), [welcome](welcome/README.md), [user-extensions](user-extensions/README.md) (the person's own), and the extensions of the packages above |
| Installing | [installer](installer/README.md), only on the medium |
| Building | [plumbing](plumbing/), what the packages share, only in their builds: the Rust programs' crate and the Makefiles' rules |

## Building a package

Each package builds from its own source archive, with its spec and native
build entry point at the root. The spec uses Fedora's macros and lists the
installed paths in `%files`. [rpms.sh](../images/build/rpms.sh) packages the
source and includes the license texts. Most packages use a GNU Makefile
with `install` under `DESTDIR` and `PREFIX`. The installer uses CMake.

What every Makefile does alike is plumbing's
[package.mk](plumbing/make/package.mk), which it includes, from `PLUMBING`
or else where `shapebit-plumbing-make` installs it, and which its spec
BuildRequires: the paths, `help`, the test levels, the catalogs, the shell's
part (`install-shell-extension`), and Cargo's build. A Makefile names its package
(`NAME`) and adds only its own install lines. The repository's tools and
testkit point `PLUMBING` at this tree.

A package's root holds its metadata: its spec, its build entry point, its
README, and what it adds to the compositor (`shortcuts.lua`). Each part of the
feature has a folder of its own, named for what it does, with its code, data,
and tests: the assistant's `daemon/`, `actions/`, `models/`, and `skills/`;
capture's `camera/` and `silence/`; speech's `hearing/` and `engine/`.
A package that is a single part, such as identity, stays flat, and no
folder holds a single file.

A QML module that other packages import, such as Themes, is in its package's
`qml-library/`, in the folders Qt finds it by (`qml-library/ShapeBit/Themes/`),
so that `qml-library/` is the folder to import from.

What a package adds to the shell is always in its `shell-extension/`, even when that is
all the package is, such as the clock: its QML module, `extension.qml`, and
its `defaults.json`. Where the package has a `NAME-shell` subpackage, `shell-extension/`
is exactly what that holds. A module of more than about 12 files has a folder
for each sub-feature, such as devices' `battery/` and `displays/`, which its
`qmldir` lists; a file in one imports its own module (`qs.NAME`) for the
others, as the shell's `qs.services` does. A QML file keeps its name when it
moves: the name is its translations' context. The tests of the whole package, such as its system
tests, sit at its root, or in its `tests/` when there are several
([testing](../testkit/README.md#layout)).

The [repository tools](../tools/README.md) check and test these packages.
[conformance.py](../tools/dev/conformance/conformance.py) checks installation,
licenses, units, and package dependencies. A Makefile can list source files
used only for building in `BUILD_ONLY`, such as the wallpapers' build; files
it installs in another form in `CONVERTED`, such as the wallpaper's PNGs,
installed as JPEGs, whose licenses still count; and folders of others'
license texts in `NOTICES`, which its License does not name.
`make lint` lints the shell's QML and every QML module's against the
checkout's modules, by their declarations in `qmldir`
([lint.py](../tools/dev/lint/lint.py)).

Tests find their package with `package_dir(__file__)`. Tests that need another
package use `sibling(NAME, __file__)`, which skips when the other package is
absent. See [testkit](../testkit/README.md) for discovery and levels.
[The standalone test](../tools/dev/tests/test_standalone.py) builds and
packages Themes from an isolated directory.

A runtime piece that several features share, such as a QML module, is a
package of its own that they require, as Themes is. What a package adds to the
shell, a shell extension, provides `shell-extension(NAME)`. A package that is
only that requires the shell; one with a part that works without the shell,
such as a program, a service, or the compositor, puts what it adds to the
shell in a subpackage, `NAME-shell`, which requires the rest, so that the part
never requires the shell: the installer's medium holds network and licenses
without it. Another package that imports the module requires `NAME-shell`
(conformance.py).

Software that Fedora lacks is packaged and published separately, from its
recipe in the repository's [third-party/](../third-party/README.md); the
package that needs it requires it.

## Names

Sources keep plain, standard names: gettext's `po/`, `schema/` for JSON
schemas, units and `NAME.tmpfiles`/`NAME.sysusers` by type, D-Bus files by
their bus name (`software.shapebit.Installer.conf`). What lands in a namespace
every Fedora package shares carries the vendor name, as the RPMs do; the
install rule gives it, never the source:

| Installed | Name |
| --- | --- |
| units, tmpfiles, sysusers, `/usr/bin` programs, system users | `shapebit-NAME` (package.mk's `install-units`) |
| private files | `/usr/share/shapebit`, `/usr/libexec/shapebit`, `/usr/lib64/shapebit`, and `shapebit/` in each person's XDG folders |
| state, runtime, configuration | `/var/lib/shapebit/NAME`, `/run/shapebit/NAME`, `/etc/shapebit/NAME.conf` |
| gettext catalogs | `/usr/share/locale/LANG/LC_MESSAGES/shapebit-PACKAGE.mo`; Qt's `.qm` stay private |
| QML modules, Python modules | `ShapeBit.NAME`, `shapebit.NAME` |
| desktop entries, D-Bus names | `software.shapebit.NAME` |
| dracut modules, themes, session | `90shapebit-NAME`; `shapebit`; `shapebit` |
| others' license texts a package installs | in its folder, `licenses/shapebit-PACKAGE/NAME`, as the extras' models |

Drop-ins in another program's folder (`chronyd.service.d/`, `environment.d`,
presets) keep functional names. [test_unit_names.py](../tools/dev/tests/test_unit_names.py)
checks that every unit a file names is installed.
