# Testkit

How ShapeBit is tested, and the library that every test runs with. Tests
live with the code they test, arranged as their package likes; their markers
say their level. This library holds what the tests share: the pytest plugin,
the fixtures and fakes, the system tests' fixtures, and the machines that the
OS is tested on, which `dev machine` also runs ([tools](../tools/README.md)).
What the tests and the machines run with is in the development image's
composition ([development.spec](../images/development/development.spec)).
It runs from the tree, in the development image, which installs those; no
image has it, and it uses nothing of tools/.

## Levels

| Level | What it tests | How a test says it | Command |
| --- | --- | --- | --- |
| unit | A function or a class, in the test's own process | no marker; Rust's inline `#[cfg(test)]`; CTest's label `unit`; a QML test (`tst_*.qml`) | `make test-unit` |
| integration | A program whole, on this computer, against made-up services | `pytestmark = pytest.mark.integration`; CTest's label `integration` | `make test-integration` |
| system | The built OS on a machine: the image, the medium, the installed system, an update | one of `system_installed`, `system_image`, `system_medium`, `system_update` | `make test-system`, `test-system-image`, `test-system-medium`, `test-system-update` |
| e2e | What a person does, through the screen, from installing on (openQA) | a module in the root's [e2e/](../e2e/README.md), which `main.pm` loads | `make test-e2e` |

`make test` runs the unit and integration tests, and `make check` lint and
validation too ([lint](../tools/dev/lint/lint.py)): all that needs no image, at
every push. Every command takes `PACKAGE=`, and each run leaves
`build/results/<time>-<name>/`, with JUnit's `junit.xml`. In a package's own
folder, `make test-unit` and `make test-integration` run its tests alone.

A bug becomes a test at the first level that can catch it. A test that a level
refuses belongs at the next one.

## Layout

A test of one file or program sits beside it, named for it: `test_<name>.py`
or `tst_<name>.qml`, such as `daemon/test_assistant.py` beside the assistant's
program, or `services/arrangement/tst_bars.qml` beside `bars.js`. A test of the whole, such
as a system test of the installed package, or a check of every file, sits at
the root of what it tests: a package, an image, or the repository; in its
`tests/` when there are several. Native
suites stay where their tool looks: CTest's in the installer's `tests/`, Rust's
inline. Pytest collects them all, and `tst_*.qml` too, wherever they are; the
markers, not the folder, say the level. Install rules leave tests out, and
conformance fails on an installed one ([conformance](../tools/dev/conformance/conformance.py)).

## Rules

The plugin ([plugin.py](plugin.py)), which the root
[pytest.ini](../pytest.ini) loads (`-p testkit.plugin` elsewhere, as
tools/dev's test_standalone.py runs a package alone), reads a test's level from its markers and holds it to it:

- **unit**: no network socket, no subprocess, one second a test; a test that
  needs more fails, saying to mark it `integration`. The plugin marks unit
  tests `unit`, so that `-m unit` selects them.
- **integration**: a minute a test.
- **system**: exactly one `system_*` marker, which says the machine.
- No test has two levels.
- **In CI**, a test that a `skipif` skips fails instead: a missing tool must
  not pass for a passing test.

Tests import by file, so tests of different packages may share a name.
Integration tests are Python, whatever language the program is.

| File | What it is |
| --- | --- |
| [plugin.py](plugin.py) | The levels' rules, and the QML tests' runner. |
| [fixtures.py](fixtures.py) | What integration tests share: `serve` and `http_server`, an HTTP server on this computer; `system_bus` and `session_bus`, buses of their own for dbusmock's made-up services. `fake`, a made-up system service from `fakes/`, which the simulator uses too. |
| [`__init__.py`](__init__.py) | `package_dir(__file__)` and `sibling(NAME, __file__)`: how a test finds its package's files, and another's, wherever the package lives: the nearest folder above the test with a spec, or a folder of `tools/` or of the root, such as this one. |
| [system.py](system.py) | What system tests share: `host`, Testinfra's view of the machine; `sh`, `succeeds`, `wait_until`, `setting`, `recovery_key`. |
| [machines.py](machines.py) | The machines, which `dev machine` runs: `make disk`, `vm`, `ssh`, `devices`, `publish`, `update-vm`, and `make sync`; the tests' own settings, such as the first owner. |

## System tests: pytest and Testinfra

A system test reads the machine only through `host`, never the files where
pytest runs. pytest runs in the development image
([development](../tools/README.md)), with KVM; Testinfra reaches the
machine over SSH, so nothing is copied to or installed in the system under
test. The engine, which runs the update registry, is the host's.

- **Machines.** `--machine` chooses what `host` is: `clone`, a disposable
  clone of the installed machine for each run (a disk overlay with copies of
  its EFI variables and TPM state), which an installed disk unlocks only with;
  `ssh://ADDRESS[:PORT]`, a machine that runs already; or `container://IMAGE`,
  a container of the image with no network, which Testinfra reaches through
  the engine.
- **Reboots.** A test that reboots calls `machine.reboot()`, which waits for a
  new boot; the tests after it see the machine as it came back.
- **Updates.** `make test-system-update` moves a clone to `NEXT_ARCHIVE`'s
  build ([test_to_next.py](../packages/updates/tests/test_to_next.py), marked
  `system_update(when="before")`), runs the installed system's tests on it,
  then moves it to `NEXT2_ARCHIVE`'s and rolls back
  ([test_rollback.py](../packages/updates/tests/test_rollback.py),
  `when="after"`). A test marked `system_installed(update=False)` stays out,
  such as the reboots that the update test does enough of. Both builds are the
  image under test as other versions
  ([update.Containerfile](updates.Containerfile)), sealed again,
  which `make update-builds` makes in minutes.
- **The medium.** `make disk` runs the `system_medium` tests before installing
  from a medium built from this commit. `CHECK_MEDIUM=1` also runs them on a
  medium built from another commit. `make test-system-medium` runs only them.
- **The recovery key** stays on the host, and reaches the machine over
  standard input ([test_recovery_key.py](../packages/boot/tests/test_recovery_key.py)).
- **After each run**, the journal, the failed units, `bootc status`, and the
  serial console are kept with the results.

A disk result says nothing about the installer's pages, and `make test-e2e`
covers less of the system's details: a release needs both. The system tests
and openQA compare the running image's digest with the recorded one, so a
result can't describe another build. Every machine attaches the medium as a
snapshot, so it stays byte for byte what `build/medium.img.json` records.

## End to end: openQA

The end-to-end tests are in the root's [e2e/](../e2e/README.md);
`dev e2e` ([e2e.py](../tools/dev/e2e/e2e.py)) runs them and `dev e2e needle` makes
their needles.

## Machines

`make disk` installs the way a person does ([machines.py](machines.py)):
it boots the medium in QEMU with an empty disk of `DISK_SIZE`, runs the
medium's tests, and installs through `installerctl`, the command-line client
of the installer's D-Bus interface. It tests only a medium built from the
tree's commit: a published one, such as the latest medium that the update
test installs, was tested by its own release. It never builds a disk any
other way. `make medium-vm` opens the same machine in a window.

The installed machine's files are in `build/vm/`: its disk, console, and
secrets. Its EFI variables (`build/vm/efivars.qcow2`) and TPM state
(`build/vm/tpm/`) belong to it, and the medium and the disk share them; `make
disk` resets them. On a new machine, the firmware starts with Microsoft's
keys, so shim's MOK manager asks to enroll the image's certificate once;
`machines.py` answers it, as a person would.

The test settings, such as the first owner and the locale that the installer
is given, are in `machines.py`, each overridable from the environment: `make
disk OWNER_NAME=someone`. The build's are in the Makefile.

**Development access.** Images and disks contain no credentials. The machines
get the SSH key in `build/vm/ssh/` as the systemd credential
`ssh.authorized_keys.root`, and `ssh.listen`, which starts SSH, off on every
computer, and opens the firewall for it; systemd takes credentials from the
firmware only in a virtual machine. `make disk` gives the installer the first owner,
`OWNER_NAME`, with the password in `build/vm/owner-password`, `shapebit` unless
that file holds another, and the installer's settings; the recovery key goes
to `build/vm/recovery-key`. There is no root password. `make vm` boots the disk
in a window; `make ssh` opens a shell in it.

**Updates from a local build.** `make publish` pushes the image to a registry
container of the host's engine (`dev machine publish`), which it starts unless
it runs. The machine marks it insecure, as it serves plain HTTP, and switches
to it through `10.0.2.2`:

```bash
printf '[[registry]]\nlocation = "10.0.2.2:5000"\ninsecure = true\n' \
  >/etc/containers/registries.conf.d/50-dev-registry.conf
bootc switch 10.0.2.2:5000/shapebit-desktop:dev
```

**Real hardware.** A medium built locally is signed with the development
keys; later updates from `latest` would need the release keys enrolled too.
Write `build/medium.img` to a USB drive of at least 8 GB with `dd`, and
install as the [guide](../guide/Install.md) says. To run the system
tests on it, log in on a console (Ctrl+Alt+F3), connect to the network, allow
root to log in with `build/vm/ssh/id_ed25519.pub`, and run
`make test-system GUEST=ADDRESS IMAGE_DIGEST=sha256:... OWNER_NAME=... LOCALE=... KEYBOARD_LAYOUT=... TIME_ZONE=...`.
On the medium, `journalctl -b -u shapebit-installer-backend.service` shows the
installation.

## In CI

| Workflow | Starts | Does |
| --- | --- | --- |
| Verification | Every push and pull request | Lint, validation, and the unit and integration tests of the packages the change touches ([changed.py](../tools/dev/changed/changed.py)), then, when the image's inputs change, the image's system tests with a throwaway key; each stage only if the one before passed |
| Candidate | Weekly (Monday, UTC), or by hand | Builds the image without a cache, signed with the release keys, with its sources and SBOM; installs `latest` with `medium:latest`, updates it to the candidate, runs the system tests and openQA's desktop modules (`FLOW=update`); if all pass, drafts the release |
| Release | By hand | Copies the candidate to `desktop:<version>`, signs it, and moves `desktop:latest` to it, or undoes the last release; then prunes ([release](../release/README.md)) |
| Medium | Monthly (the 1st, UTC), or by hand | Builds the installer from `desktop:latest`, runs the system tests and openQA in full (`FLOW=install`), and after approval publishes it |

A change touches the packages with changed files, and those that depend on
them: whose specs require them, or whose tests read their files. Every
package's tests run with this one's plugin, so a change here touches every
package; so does a change outside `packages/`, or to what all packages share.
Candidate and Medium test every package.

So each week a new OS, tested on the path existing computers take, and each
month a new installer, from the OS that is out. An installer code fix needs
Candidate, Release, and then Medium. Candidate's **Bootstrap**
skips the update tests while no installer exists yet.

The jobs on VMs are one reusable workflow, `vm-test.yml`. A flaky test job can
be re-run with **Re-run failed jobs**, using the original commit and build.
To test an existing installer medium after changing the tests, start a new
**Medium** run on `main` and enter the artifact's `sha256:…` digest in
`retest_digest`. Both VM jobs pull that digest. Publication still requires
both tests to pass and approval in the `medium` environment.
Actions artifacts hold only the test results.

A third level, an agent that explores disposable VMs, is reserved; each bug it
finds must become a system or e2e test.
