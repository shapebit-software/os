"""The images' Containerfiles: a key, a build secret, is mounted only in a
stage on Fedora's base image, BASE, and with nothing of ShapeBit's: no build
context, only files from other stages (README.md#signing)."""

import pathlib
import re

import pytest

pytestmark = pytest.mark.unit

ROOT = pathlib.Path(__file__).parent.parent
CONTAINERFILES = sorted(ROOT.glob("images/*/Containerfile")) + sorted(ROOT.glob("testkit/*.Containerfile"))


def instructions(path):
    """Each instruction, its continuation lines joined; a heredoc's body left out."""
    lines, joined, heredoc = path.read_text().splitlines(), [], None
    current = ""
    for line in lines:
        if heredoc:
            heredoc = None if line.strip() == heredoc else heredoc
            continue
        if not current and (not line.strip() or line.lstrip().startswith("#")):
            continue
        current += line.rstrip("\\") + " "
        if not line.endswith("\\"):
            joined.append(current.strip())
            if found := re.search(r"<<-?'?(\w+)'?", current):
                heredoc = found.group(1)
            current = ""
    return joined


def stages(path):
    """Each stage's name, what it is FROM, and its RUN instructions."""
    found, current = {}, None
    for instruction in instructions(path):
        if match := re.match(r"FROM\s+(\S+)(?:\s+AS\s+(\S+))?", instruction, re.I):
            current = {"from": match.group(1), "runs": []}
            found[match.group(2) or f"#{len(found)}"] = current
        elif instruction.startswith("RUN") and current is not None:
            current["runs"].append(instruction)
    return found


def root(found, name):
    """The image a stage is built on, through the stages it is FROM."""
    while found[name]["from"] in found:
        name = found[name]["from"]
    return found[name]["from"]


def secret_runs():
    for path in CONTAINERFILES:
        found = stages(path)
        for name, stage in found.items():
            for run in stage["runs"]:
                if "type=secret" in run:
                    yield path.relative_to(ROOT), found, name, run


def test_the_keys_are_mounted_somewhere():
    # Else the checks below would pass on Containerfiles they cannot read.
    assert {str(path) for path, *_ in secret_runs()} >= {
        "images/desktop/Containerfile", "images/seal/Containerfile", "images/handover/Containerfile"}


@pytest.mark.parametrize("path, found, name, run", list(secret_runs()), ids=lambda value: str(value)[:40])
def test_only_a_stage_on_fedoras_base_mounts_a_key(path, found, name, run):
    assert root(found, name) == "${BASE}", f"{path}: stage {name}"


@pytest.mark.parametrize("path, found, name, run", list(secret_runs()), ids=lambda value: str(value)[:40])
def test_a_stage_that_mounts_a_key_mounts_only_files_of_other_stages(path, found, name, run):
    for mount in re.findall(r"--mount=(\S+)", run):
        options = dict(option.split("=", 1) for option in mount.split(",") if "=" in option)
        if options.get("type") == "bind":
            assert options.get("from") in found, f"{path}: stage {name} binds {mount}"


def test_the_parsing_finds_stages_and_their_bases():
    found = stages(ROOT / "images/desktop/Containerfile")
    assert root(found, "signed") == "${BASE}"
    assert root(found, "packages-build") == "${FOUNDATION}"
