"""changed.py: which packages a change touches, for CI."""

import importlib.util
import pathlib
import pytest

pytestmark = pytest.mark.integration

ROOT = pathlib.Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location("changed", ROOT / "tools/testing/src/testing/changed.py")
changed = importlib.util.module_from_spec(spec)
spec.loader.exec_module(changed)
GRAPH = changed.dependents()


def test_a_package_touches_itself_and_what_requires_it():
    found = changed.touched(["packages/colors/colors.toml"], GRAPH)
    assert {"colors", "shell", "login", "installer"} <= found


def test_a_package_touches_the_packages_whose_tests_read_its_files():
    # packages/colors/tests/test_colors.py reads the splash's theme.
    assert "colors" in changed.touched(["packages/splash/plymouth/boot.plymouth"], GRAPH)


def test_the_tools_touch_every_package():
    for path in ("tools/testing/src/testing/fixtures.py", "tools/rpm/src/conformance.py",
                 "tools/lint/src/lint.sh"):
        assert changed.touched([path], GRAPH) == set(GRAPH)


def test_a_package_without_dependents_only_touches_itself():
    assert changed.touched(["packages/font/InstrumentSans.ttf"], GRAPH) == {"font"}


def test_dependencies_are_found_in_colocated_tests(tmp_path, monkeypatch):
    monkeypatch.setattr(changed, "PACKAGES", tmp_path)
    for name in ("daemon", "frontend"):
        package = tmp_path / name
        package.mkdir()
        (package / f"{name}.spec").touch()
    (tmp_path / "frontend" / "test_frontend.py").write_text('sibling("daemon", __file__)')
    assert changed.dependents()["daemon"] == {"frontend"}


def test_a_change_outside_the_packages_touches_every_package():
    assert changed.touched(["packages/shell/quickshell/shell.qml", "Makefile"], GRAPH) is None
    assert changed.touched(["packages/package-notes.txt"], GRAPH) is None


def test_documentation_touches_no_package():
    assert changed.touched(["packages/shell/README.md", "guide/Desktop.md"], GRAPH) == set()


def test_no_base_to_compare_with_checks_every_package():
    assert changed.changed_paths("not-a-commit") is None
