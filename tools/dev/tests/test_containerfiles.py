"""Every image stage that builds RPMs installs what their specs build with, from
the specs: the licenses stage once installed a fixed list, and failed when its
spec came to need gettext and qt6-linguist."""

import re

import pytest
from testkit import package_dir

IMAGES = package_dir(__file__).parents[1] / "images"
CONTAINERFILES = sorted(IMAGES.glob("*/Containerfile"))


def stages(containerfile):
    """Each stage's name, the stage it builds on, and its text."""
    parts = re.split(r"^FROM (\S+) AS (\S+)$", containerfile.read_text(), flags=re.M)
    return list(zip(parts[2::3], parts[1::3], parts[3::3]))


def lineage(containerfile):
    """Each stage that builds RPMs, by name, with its text and that of the
    stages it builds on in the same file: one may install what the next builds
    with, as recovery-parts does for recovery."""
    found = stages(containerfile)
    texts = {name: (base, text) for name, base, text in found}
    for name, _, text in found:
        if "rpms.sh" in text:
            whole, at = "", name
            while at in texts:
                base, part = texts[at]
                whole += part
                at = base
            yield f"{containerfile.parent.name}/{name}", whole


BUILDING = [stage for file in CONTAINERFILES for stage in lineage(file)]


def test_some_stages_build_rpms():
    assert len(BUILDING) >= 3


@pytest.mark.parametrize("text", [text for _, text in BUILDING], ids=[name for name, _ in BUILDING])
def test_a_stage_that_builds_rpms_installs_their_build_requires(text):
    assert "requires.sh --build" in text or "dnf -y builddep" in text
