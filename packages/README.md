# Packages

What the OS is made of: one folder per feature, each a package,
`shapebit-<folder>`, with everything about the feature, side by side, and no
grouping of folders. [images/](../images/README.md) builds them into the
images, each of which says what it holds in its composition.

How the computer works, from power-on to apps, and the packages of each part:

| Part | Packages |
| --- | --- |
| Starting | [boot](boot/README.md) (the boot chain), [splash](splash/), [identity](identity/) (os-release) |
| The system | [repositories](repositories/README.md), [homes](homes/) (encrypted homes), [network](network/), [sound](sound/), [updates](updates/README.md), [licenses](licenses/README.md) |
| Its look | [colors](colors/README.md), [font](font/) |
| Signing in and the session | [login](login/), [windows](windows/) (the compositor), [portal](portal/) |
| The desktop | [shell](shell/README.md), and what adds to it: [apps](apps/README.md), [assistant](assistant/README.md), [capture](capture/), [dictation](dictation/README.md), [downloads](downloads/), [extras](extras/) |
| Installing | [installer](installer/README.md), only on the medium |

Every feature has the same layout, with only the folders it needs:

| Path | What it holds |
| --- | --- |
| `<folder>.spec`, `Makefile`, `README.md` | The package: its spec, its install rules (CMake for the installer), and what the code can't say. |
| `Cargo.toml`, `.cargo/` | Its Rust programs, whose sources are in `src/`, built offline with Fedora's crates (Fedora's cargo macros in the spec). |
| `src/` | What runs: programs, modules, QML, JavaScript, Lua. |
| `system/` | How the OS runs it: systemd units, presets, tmpfiles, sysusers, and other configuration. |
| `data/` | What it reads: catalogs, images, fonts, license texts. |
| `tests/` | Its tests, arranged as it likes, each level by its markers; and `e2e/`, its openQA modules ([testing](../tools/testing/README.md)). |
| `tools/` | What serves the feature but is never installed, such as a generator or a publishing script. |
| `external/` | External packages, below. |

The `Makefile` installs every file of `src/`, `system/` and `data/`, but
Rust sources, which it builds, and nothing else ([conformance.py](../tools/rpm/src/conformance.py)).

Every package is checked and tested with the [tools](../tools/README.md),
which are not packages: they run from the tree, in the development image, and
no package includes them.

[conformance.py](../tools/rpm/src/conformance.py) checks what every package
keeps to: its spec is named for its folder, its Makefile installs every file
and no test, its License names its files' licenses, and its units parse;
its tests run it on every package here. What each image holds is not a
folder's business: the images' compositions, metapackages in
[images/](../images/README.md), say it, and their tests check it. That external
packages are pinned is repositories' test.

**Every package is a standard Fedora package**, which needs no tool of
ShapeBit's to build, and could
live in a repository of its own:

- Its `Makefile` is plain GNU make: `install` into `DESTDIR` under `PREFIX`,
  `test-unit`, `test-integration`, and, for QML, `lint`, which takes the shell
  from `SHELL_QML` (the installed one unless set) and other module folders from
  `QML_IMPORTS`; the root's `make lint` and the development image set both to
  this tree's.
- Its spec uses Fedora's own macros, with its tags written out. Source0 is the
  package's folder as a tarball, with the texts of the licenses its License
  names in `LICENSES/` ([rpmbuild.sh](../images/rpms.sh) makes it), and
  `%files` lists what it installs.
- Its tests find its files with `package_dir(__file__)` and another package's
  with `sibling(NAME, __file__)`, which skips where the package is alone.

[test_layout.py](../tools/testing/tests/test_layout.py) holds every package to it;
[test_standalone.py](../tools/rpm/tests/test_standalone.py) builds,
tests, and packages Colors in an empty folder, and the image build's
standalone stage builds homes so, with rpm-build alone.

A runtime piece that several features share, such as a QML module, is a
package of its own that they require, as Colors is. What a package adds to the
shell is part of it, with the shell required; but a package that the installer's
medium holds, which has no shell, puts that in a subpackage, `NAME-shell`, as
network and licenses do, which the desktop's composition requires.

Software that Fedora lacks is an external package in the `external/` of the
feature that needs it, such as `dictation/external/sherpa-onnx/`, built and published apart
([repositories](repositories/README.md)).
