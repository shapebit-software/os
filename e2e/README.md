# End-to-end tests

What a person does with the built medium, through its screen, from installing
on, as openQA tests it. They test the whole medium, not a package, so they are
together here, in openQA's own layout:

| Path | What it is |
| --- | --- |
| `main.pm` | The order of the modules: `FLOW=install` tests the medium and the desktop it installed; `FLOW=update` installs, updates to the candidate, then tests its desktop. |
| `tests/AREA/` | The modules, Python through Inline::Python, by the part of the OS they go through, such as `installer/` or `login/`. |
| `needles/` | The pictures that the modules match, each with its JSON. |
| `lib/sut.py` | The state beneath the screen, over SSH, through the [machines](../tools/machines/src/machines.py). |
| `vars.json` | The fixed variables of every run. |

`make test-e2e FLOW=install|update` runs them without a server, with
isotovideo in the development image and a network of its own
([run.py](../tools/testing/e2e/run.py)): each run copies this folder to its
pool. The update flow installs with the published installer, whose screens its
own release tested: it installs through `installerctl` and waits on state until
the candidate runs, so only the tree's needles are used.

## Rules

- Each module pairs what the screen shows (`assert_screen`) with the state
  beneath it (`lib/sut.py`): a check that only looks would pass on a right
  picture of a wrong system.
- Use a needle only where the picture is what is tested. Elsewhere, wait on
  state, such as `Installer page: <name>` in the journal.
- When the UI changes on purpose, change its needle in the same commit:
  `tools/testing/e2e/new-needle.py SCREENSHOT TAG X Y WIDTH HEIGHT ...`.
- A new module goes in `tests/AREA/` and in `main.pm`'s order.
- After a failure, the run's `pool/testresults/` keeps each step's screenshot,
  and `pool/` the log and `video.webm`.
