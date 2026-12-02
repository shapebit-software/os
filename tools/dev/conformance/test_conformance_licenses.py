"""The licenses: REUSE.toml's last matching annotation counts, and every
license it gives a file has a text, which a package's tarball carries: the repository's LICENSES/."""

import tomllib

from testkit import package_dir

HERE = package_dir(__file__)
ROOT = HERE.parents[1]
import conformance


def test_the_last_matching_annotation_counts():
    assert conformance.license_of("packages/shell/quickshell/shell.qml", ROOT) == "GPL-3.0-or-later"
    assert conformance.license_of("packages/themes/README.md", ROOT) == "CC-BY-SA-4.0"
    assert conformance.license_of("packages/assistant/skills/writing.md", ROOT) == "MIT"
    assert conformance.license_of("packages/splash/plymouth/watermark.png", ROOT) == "LicenseRef-Brand"


def test_every_license_has_a_text():
    named = {a["SPDX-License-Identifier"] for a in tomllib.loads((ROOT / "REUSE.toml").read_text())["annotations"]}
    assert named and not [i for i in named if not (ROOT / "LICENSES" / f"{i}.txt").exists()]
