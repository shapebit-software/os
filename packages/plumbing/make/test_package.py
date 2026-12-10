"""package.mk, as a package's Makefile includes it: what it installs of a
made-up package, and what it asks of the Makefile."""

import shutil
import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

RULES = package_dir(__file__) / "make"


@pytest.fixture
def demo(tmp_path):
    """A package that is a shell extension with a sub-feature folder, a test
    beside its code, and a catalog."""
    if not shutil.which("make"):
        pytest.skip("make is missing")
    package = tmp_path / "demo"
    (package / "shell-extension" / "parts").mkdir(parents=True)
    (package / "shell-extension" / "qmldir").write_text("module qs.demo\nPart 1.0 parts/Part.qml\n")
    (package / "shell-extension" / "extension.qml").write_text("Extension {}\n")
    (package / "shell-extension" / "defaults.json").write_text("{}\n")
    (package / "shell-extension" / "logic.js").write_text("")
    (package / "shell-extension" / "tst_logic.qml").write_text("")
    (package / "shell-extension" / "parts" / "Part.qml").write_text("Item {}\n")
    (package / "shell-extension" / "parts" / "test_part.py").write_text("")
    (package / "Makefile").write_text(
        "NAME := demo\n"
        "include $(PLUMBING)/package.mk\n"
        "install: install-shell-extension ## Install into DESTDIR\n")
    return package


def make(package, *arguments):
    return subprocess.run(["make", "-s", "--no-print-directory", "-C", package, f"PLUMBING={RULES}", *arguments],
                          capture_output=True, text=True)


def test_installs_the_shell_extension_as_shell_has_it_without_its_tests(demo, tmp_path):
    root = tmp_path / "root"
    assert make(demo, "install", f"DESTDIR={root}").returncode == 0
    shell = root / "usr/share/shapebit/shell"
    assert sorted(str(p.relative_to(shell)) for p in shell.rglob("*") if p.is_file()) == [
        "demo/defaults.json", "demo/logic.js", "demo/parts/Part.qml", "demo/qmldir", "extensions/demo.qml"]


def test_the_shells_module_may_have_another_name(demo, tmp_path):
    root = tmp_path / "root"
    assert make(demo, "install", f"DESTDIR={root}", "SHELL_MODULE=demos").returncode == 0
    assert (root / "usr/share/shapebit/shell/demos/qmldir").is_file()
    assert (root / "usr/share/shapebit/shell/extensions/demo.qml").is_file()


def test_lists_the_targets_of_the_package_and_the_rules(demo):
    listed = make(demo, "help").stdout
    assert "install\tInstall into DESTDIR" in listed
    assert "test-unit\tRun the unit tests" in listed


def test_a_catalog_is_declared_as_converted(demo):
    (demo / "po").mkdir()
    (demo / "po" / "de.po").write_text("")
    declared = make(demo, "--eval", "converted: ; @echo '$(CONVERTED)'", "converted").stdout.split()
    assert declared == ["po/*.po"]


def test_a_makefile_without_its_name_is_refused(demo, tmp_path):
    (demo / "Makefile").write_text("include $(PLUMBING)/package.mk\ninstall: install-shell-extension\n")
    result = make(demo, "install", f"DESTDIR={tmp_path / 'root'}")
    assert result.returncode != 0
    assert "NAME is not set" in result.stderr


def test_rust_rules_only_for_a_package_with_a_cargo_toml(demo):
    assert "build\tBuild the Rust programs" not in make(demo, "help").stdout
    (demo / "Cargo.toml").write_text("")
    assert "build\tBuild the Rust programs" in make(demo, "help").stdout
