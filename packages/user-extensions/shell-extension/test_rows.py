"""The picture row (ImageRow.qml) loads, which qmllint does not check:
setting a read-only property there made the whole bridge, and every user
extension, fail to load. It imports only QtQuick, so qmltestrunner loads it
beside a test of its own."""

import shutil
import subprocess

import pytest
from testkit import package_dir

BRIDGE = package_dir(__file__) / "shell-extension"

pytestmark = pytest.mark.integration

TEST = """import QtQuick
import QtTest

TestCase {
    name: "Rows"

    function test_each_row_loads() {
        for (const file of ["ImageRow.qml"]) {
            const component = Qt.createComponent(file);
            compare(component.status, Component.Ready, file + ": " + component.errorString());
            const made = component.createObject(this, { row: { data: { value: 0.5 } }, width: 100 });
            verify(made !== null, file);
            made.destroy();
        }
    }
}
"""


def test_the_picture_row_loads(tmp_path):
    runner = shutil.which("qmltestrunner-qt6") or shutil.which("qmltestrunner")
    if not runner:
        pytest.skip("qmltestrunner is missing: run in the development image")
    for name in ("ImageRow.qml",):
        shutil.copy(BRIDGE / name, tmp_path)
    (tmp_path / "tst_rows.qml").write_text(TEST)
    done = subprocess.run([runner, "-platform", "offscreen", "-input", str(tmp_path / "tst_rows.qml")],
                          capture_output=True, text=True)
    assert done.returncode == 0, done.stdout + done.stderr
