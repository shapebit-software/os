"""Every image stage that builds RPMs installs what their specs build with, from
the specs: the licenses stage once installed a fixed list, and failed when its
spec came to need gettext and qt6-linguist."""

import re

import pytest
from testkit import package_dir

IMAGES = package_dir(__file__).parents[1] / "images"
CONTAINERFILES = sorted(IMAGES.glob("*/Containerfile"))


def stages(containerfile):
    """Each stage's name and text."""
    parts = re.split(r"^FROM \S+ AS (\S+)$", containerfile.read_text(), flags=re.M)
    return list(zip(parts[1::2], parts[2::2]))


BUILDING = [(f"{file.parent.name}/{name}", text) for file in CONTAINERFILES
            for name, text in stages(file) if "rpms.sh" in text]


def test_some_stages_build_rpms():
    assert len(BUILDING) >= 3


@pytest.mark.parametrize("text", [text for _, text in BUILDING], ids=[name for name, _ in BUILDING])
def test_a_stage_that_builds_rpms_installs_their_build_requires(text):
    assert "requires.sh --build" in text or "dnf -y builddep" in text
