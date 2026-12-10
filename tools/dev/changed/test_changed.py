"""changed.py: which packages a change touches, for CI."""

import pytest
from testkit import package_dir

import changed

pytestmark = pytest.mark.integration

ROOT = package_dir(__file__).parents[1]
GRAPH = changed.dependents()


def test_a_package_touches_itself_and_what_requires_it():
    found = changed.touched(["packages/themes/palette.toml"], GRAPH)
    assert {"themes", "shell", "login", "installer"} <= found


def test_a_package_touches_the_packages_whose_tests_read_its_files():
    # packages/themes/test_themes.py reads the splash's theme.
    assert "themes" in changed.touched(["packages/splash/plymouth/boot.plymouth"], GRAPH)


def test_the_tools_touch_every_package():
    for path in ("tools/dev/conformance/conformance.py", "tools/dev/lint/lint.py"):
        assert changed.touched([path], GRAPH) == set(GRAPH)


def test_the_testing_library_touches_everything():
    # None: every package, and the library's own tests too.
    assert changed.touched(["testkit/fixtures.py"], GRAPH) is None


def test_plumbings_rules_touch_every_package_that_builds_with_them():
    found = changed.touched(["packages/plumbing/make/package.mk"], GRAPH)
    assert set(GRAPH) - {"installer"} <= found


def test_a_package_without_dependents_only_touches_itself():
    assert changed.touched(["packages/identity/Makefile"], GRAPH) == {"identity"}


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
