# Packages

What the OS is made of: one folder per feature, each a package,
`shapebit-<folder>`, with everything about the feature. `system` requires
every feature. [image/](../image/README.md) builds them into the images.

Every feature has the same layout, with only the folders it needs:

| Path | What it holds |
| --- | --- |
| `<folder>.spec`, `Makefile`, `README.md` | The package: its spec, its install rules (CMake for the installer), and what the code can't say. |
| `Cargo.toml`, `.cargo/` | Its Rust programs, whose sources are in `src/`, built offline with Fedora's crates (Fedora's cargo macros in the spec). |
| `src/` | What runs: programs, modules, QML, JavaScript, Lua. |
| `system/` | How the OS runs it: systemd units, presets, tmpfiles, sysusers, and other configuration. |
| `data/` | What it reads: catalogs, images, fonts, license texts. |
| `tests/` | Its tests, arranged as it likes, each level by its markers; and `e2e/`, its openQA modules ([testing](testing/README.md)). |
| `tools/` | What serves the feature but is never installed, such as a generator or a publishing script. |
| `external/` | External packages, below. |

The `Makefile` installs every file of `src/`, `system/` and `data/`, but
Rust sources, which it builds, and nothing else ([conformance.py](packaging/src/conformance.py)).

Three folders are the tools that every package is checked and tested with.
They are not packages: each runs from the tree, in the development image,
which installs what it runs with, its `requires`; no image has them, and no
package includes them ([image/requires.sh](../image/requires.sh) `--tools`):

| Tool | What it is |
| --- | --- |
| [packaging](packaging/README.md) | How a package is checked: the rules every package keeps to, rpmlint's accepted findings, and the license texts. |
| [linting](linting/README.md) | How code is checked without running it (`make lint`). |
| [testing](testing/README.md) | How everything is tested: the levels, the fixtures, the machines, openQA. |

[conformance.py](packaging/src/conformance.py) checks what every package
keeps to: its spec is named for its folder, its Makefile installs every file
and no test, its License names its files' licenses, and its units parse;
packaging's tests run it on every package here. That shapebit-system requires
every feature is system's own test, and that external packages are pinned is
repositories'.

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
  names in `LICENSES/` ([rpmbuild.sh](../image/rpmbuild.sh) makes it), and
  `%files` lists what it installs.
- Its tests find its files with `package_dir(__file__)` and another package's
  with `sibling(NAME, __file__)`, which skips where the package is alone.

[test_layout.py](testing/tests/test_layout.py) holds every package to it;
packaging's [test_standalone.py](packaging/tests/test_standalone.py) builds,
tests, and packages Colors in an empty folder, and the image build's
standalone stage builds homes so, with rpm-build alone.

A runtime piece that several features share, such as a QML module, is a
package of its own that they require, as Colors is.

Software that Fedora lacks is an external package in the `external/` of the
feature that needs it, such as `dictation/external/sherpa-onnx/`, built and published apart
([repositories](repositories/README.md)).
