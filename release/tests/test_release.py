"""release/release.py: the command line, without registries or GitHub."""

import importlib.util
import pathlib

import pytest

# By its path: `import release` would find the folder release/, which pytest
# imports its tests from.
spec = importlib.util.spec_from_file_location("release_command", pathlib.Path(__file__).parents[1] / "release.py")
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


def test_the_command_line_refuses_wrong_arguments(monkeypatch):
    called = []
    monkeypatch.setitem(release.COMMANDS, "prune", (0, "--dry-run", lambda *args: called.append(args)))
    release.main("prune")
    release.main("prune", "--dry-run")
    assert called == [(), (True,)]
    for args in [("prune", "--force"), ("digest", "a"), ("nothing",), ()]:
        with pytest.raises(SystemExit):
            release.main(*args)
