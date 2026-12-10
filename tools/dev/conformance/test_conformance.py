"""conformance.py: what every package keeps to, on every package of this
repository, and on a made-up one."""

import textwrap

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

HERE = package_dir(__file__)
import conformance

FEATURES = sorted(p.parent for p in (HERE.parents[1] / "packages").glob("*/*.spec"))
UNITS = [unit for feature in FEATURES for unit in conformance.units(feature)]


def name(path):
    return path.name


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_package_is_named_for_its_folder(feature):
    assert conformance.name_problems(feature) == []


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_summary_and_description_line_fits_rpmlint(feature):
    assert conformance.text_problems(feature) == []


def test_a_long_summary_or_description_line_is_found(tmp_path):
    feature = tmp_path / "demo"
    feature.mkdir()
    (feature / "demo.spec").write_text(f"Summary: {'s' * 80}\n%description\n{'d' * 80}\n\n%prep\n{'p' * 80}\n")
    assert conformance.text_problems(feature) == ["demo.spec:1: longer than 79 characters",
                                                   "demo.spec:3: longer than 79 characters"]


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_package_installs_its_files_and_no_test(feature):
    assert conformance.install_problems(feature) == []


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_license_names_the_licenses_of_the_installed_files(feature):
    assert conformance.license_problems(feature) == []


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_package_requires_the_qml_modules_it_imports(feature):
    assert conformance.qml_problems(feature) == []


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_shell_extension_is_provided_as_one(feature):
    assert conformance.extension_problems(feature) == []


@pytest.mark.parametrize("feature", FEATURES, ids=name)
def test_every_package_requires_the_programs_it_runs(feature):
    assert conformance.helper_problems(feature) == []


@pytest.mark.parametrize("unit", UNITS, ids=lambda u: f"{u.parents[1].name}/{u.name}")
def test_every_unit_parses(unit):
    assert conformance.unit_problems(unit) == []


def test_a_file_that_nothing_installs_and_a_wrong_name_are_found(tmp_path):
    feature = tmp_path / "demo"
    (feature / "runtime").mkdir(parents=True)
    (feature / "kept").write_text("kept")
    (feature / "runtime" / "forgotten").write_text("forgotten")
    (feature / "demo.spec").write_text("Name: shapebit-other\nLicense: GPL-3.0-or-later\n")
    (feature / "Makefile").write_text(textwrap.dedent("""\
        install:
        \tinstall -Dm644 -t $(DESTDIR)/usr/share/demo kept
        """))
    (tmp_path / "REUSE.toml").write_text('version = 1\n[[annotations]]\npath = "**"\nSPDX-License-Identifier = "MIT"\n')
    found = conformance.problems(feature)
    assert "demo.spec: Name is not shapebit-demo" in found
    assert "demo: not installed by its Makefile: runtime/forgotten" in found
    assert "demo.spec: License names GPL-3.0-or-later; its files are MIT" in found
    assert len(found) == 3


def test_a_converted_file_counts_for_licenses_not_for_installing(tmp_path):
    feature = tmp_path / "demo"
    (feature / "pictures").mkdir(parents=True)
    (feature / "pictures" / "sky.png").write_text("png")
    (feature / "pictures" / "sea.png").write_text("png")
    (feature / "demo.spec").write_text("Name: shapebit-demo\nLicense: MIT\n")
    # A list that goes on in the next line, as make reads it.
    (feature / "Makefile").write_text(textwrap.dedent("""\
        CONVERTED := pictures/sky.png \\
          pictures/sea.png
        install:
        \tmkdir -p $(DESTDIR)/usr/share/demo && echo jpg > $(DESTDIR)/usr/share/demo/sky.jpg
        """))
    (tmp_path / "REUSE.toml").write_text('version = 1\n[[annotations]]\npath = "**"\nSPDX-License-Identifier = "CC-BY-SA-4.0"\n'
                                         '[[annotations]]\npath = "demo/Makefile"\nSPDX-License-Identifier = "MIT"\n')
    assert conformance.problems(feature) == ["demo.spec: License names MIT; its files are CC-BY-SA-4.0"]


def test_a_program_counts_for_licenses_as_its_rust_sources(tmp_path):
    feature = tmp_path / "demo"
    (feature / "program").mkdir(parents=True)
    (feature / "program" / "main.rs").write_text("fn main() {}\n")
    (feature / "demo.service").write_text("[Service]\nExecStart=/usr/libexec/demo\n")
    (feature / "demo.spec").write_text("Name: shapebit-demo\nLicense: MIT\n")
    (feature / "Makefile").write_text("install:\n\tinstall -Dm644 demo.service $(DESTDIR)/usr/lib/systemd/user/demo.service\n")
    (tmp_path / "REUSE.toml").write_text('version = 1\n[[annotations]]\npath = "**"\nSPDX-License-Identifier = "GPL-3.0-or-later"\n'
                                         '[[annotations]]\npath = ["demo/Makefile", "demo/*.service"]\nSPDX-License-Identifier = "MIT"\n')
    assert conformance.license_problems(feature) == ["demo.spec: License names MIT; its files are GPL-3.0-or-later AND MIT"]


def test_an_imported_qml_module_not_required_is_found(tmp_path):
    (tmp_path / "theme" / "src" / "Theme").mkdir(parents=True)
    (tmp_path / "theme" / "src" / "Theme" / "qmldir").write_text("module Theme\n")
    (tmp_path / "panel" / "src").mkdir(parents=True)
    (tmp_path / "panel" / "src" / "Panel.qml").write_text("import QtQuick\nimport Theme\n\nItem {}\n")
    (tmp_path / "panel" / "panel.spec").write_text("Name: shapebit-panel\n")
    assert conformance.qml_problems(tmp_path / "panel") == [
        "panel.spec: imports the QML module Theme but does not require shapebit-theme"]
    (tmp_path / "panel" / "panel.spec").write_text("Name: shapebit-panel\nRequires: shapebit-theme = 1\n")
    assert conformance.qml_problems(tmp_path / "panel") == []


def test_a_program_run_by_its_path_not_required_is_found(tmp_path):
    (tmp_path / "queue" / "src").mkdir(parents=True)
    (tmp_path / "queue" / "src" / "queue").write_text("#!/usr/bin/python3\n")
    (tmp_path / "panel" / "system").mkdir(parents=True)
    (tmp_path / "panel" / "system" / "panel.service").write_text("[Service]\nExecStart=/usr/libexec/shapebit/queue run\n")
    (tmp_path / "panel" / "panel.spec").write_text("Name: shapebit-panel\n")
    assert conformance.helper_problems(tmp_path / "panel") == [
        "panel.spec: runs queue but does not require shapebit-queue"]
    (tmp_path / "panel" / "panel.spec").write_text("Name: shapebit-panel\nRequires: shapebit-queue = 1\n")
    assert conformance.helper_problems(tmp_path / "panel") == []
