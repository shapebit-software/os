# Packaging

How every package is checked: the rules a package keeps to, the rpmlint
findings that are accepted, and the repository's license texts. A tool: it
runs from the tree, in the development image, which installs what it runs
with ([requires](requires)); no image has it, and no package includes it.

| File | What it is |
| --- | --- |
| `src/conformance.py` | What every package keeps to, checked on one package: its spec named for its folder, its files installed and no test, its License, its units, the QML modules it imports required. Its tests run it on every package. |
| `external/recipes.py` | Discovers the nested RPM recipes used by validation, `make rpm`, and publishing. |
| `data/rpmlint.toml` | The rpmlint findings that are accepted, and why; the image build runs rpmlint on every package. |
| `data/licenses/` | Every license text of the repository, which its root `LICENSES` links to; a package's tarball carries those its License names ([rpmbuild.sh](../../images/rpms.sh)). |
| `tests/` | Also that a package builds alone (`test_standalone.py`) and that every spec parses as rpm reads it (`test_specs.py`). |

A package needs nothing of this to build: its Makefile is plain GNU make and
its spec uses Fedora's own macros ([packages](../README.md)).
