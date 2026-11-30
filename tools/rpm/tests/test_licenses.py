"""The licenses: REUSE.toml's last matching annotation counts, and every
license it gives a file has a text, which a package's tarball carries: the repository's LICENSES/."""

import importlib.util
import tomllib

from testing import package_dir

HERE = package_dir(__file__)
ROOT = HERE.parents[1]
spec = importlib.util.spec_from_file_location("conformance", HERE / "src/conformance.py")
conformance = importlib.util.module_from_spec(spec)
spec.loader.exec_module(conformance)


def test_the_last_matching_annotation_counts():
    assert conformance.license_of("packages/shell/quickshell/shell.qml", ROOT) == "GPL-3.0-or-later"
    assert conformance.license_of("packages/colors/README.md", ROOT) == "CC-BY-SA-4.0"
    assert conformance.license_of("packages/assistant/skills/writing.md", ROOT) == "MIT"
    assert conformance.license_of("packages/splash/plymouth/watermark.png", ROOT) == "LicenseRef-Brand"


def test_every_license_has_a_text():
    named = {a["SPDX-License-Identifier"] for a in tomllib.loads((ROOT / "REUSE.toml").read_text())["annotations"]}
    assert named and not [i for i in named if not (ROOT / "LICENSES" / f"{i}.txt").exists()]
