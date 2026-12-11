"""Selecting a built medium and collecting its publication files."""

import json
import pathlib

import pytest

import medium


VERSION = "202612102158"
DIGEST = "sha256:" + "a" * 64


@pytest.fixture
def artifact(tmp_path, monkeypatch):
    refs = []
    sources = tmp_path / "sources"
    sources.mkdir()
    (sources / "installer.src.rpm").write_bytes(b"source")
    tar = tmp_path / medium.SOURCES_TAR
    medium.sources.write_tar(sources, tar)
    record = {"version": VERSION, "sources_sha256": medium.outputs.sha256(tar)}

    def pull(ref, directory):
        refs.append(ref)
        directory = pathlib.Path(directory)
        directory.mkdir(exist_ok=True)
        if ref.endswith(f"@{DIGEST}"):
            (directory / medium.RECORD_FILE).write_text(json.dumps(record))
        else:
            (directory / "installer.src.rpm").write_bytes(b"source")

    monkeypatch.setattr(medium.registry, "pull", pull)
    monkeypatch.setattr(medium.registry, "registry_digest", {f"{medium.MEDIA}:{VERSION}": DIGEST}.get)
    return refs


def test_pinning_a_pushed_medium_prints_its_digest(artifact, capsys):
    medium.pin(VERSION)
    assert capsys.readouterr().out == f"DIGEST={DIGEST}\n"
    with pytest.raises(SystemExit, match="does not exist"):
        medium.pin("1234")


@pytest.mark.parametrize("ref", [VERSION, DIGEST])
def test_publication_collects_the_pinned_medium_and_its_sources(artifact, tmp_path, ref):
    out = tmp_path / "upload"
    medium.files(ref, out)
    assert artifact == [f"{medium.MEDIA}@{DIGEST}", f"{medium.MEDIA}:{VERSION}-sources"]
    assert (out / medium.SOURCES_TAR).read_bytes() == (tmp_path / medium.SOURCES_TAR).read_bytes()


def test_publication_rejects_a_medium_whose_version_tag_moved(artifact, tmp_path, monkeypatch):
    monkeypatch.setattr(medium.registry, "registry_digest", lambda ref: "sha256:" + "b" * 64)
    with pytest.raises(SystemExit, match="no longer points"):
        medium.files(DIGEST, tmp_path / "upload")
    assert artifact == [f"{medium.MEDIA}@{DIGEST}"]
