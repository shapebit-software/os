"""packages/about/storage/storage, on made-up folders: each file once, what
cannot be read as nothing."""

import json
import os
import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

STORAGE = package_dir(__file__) / "storage" / "storage"


def measure(tmp_path):
    env = {**os.environ, "HOME": str(tmp_path / "home"), "XDG_DATA_HOME": str(tmp_path / "home" / "data"),
           "STORAGE_DISK": str(tmp_path), "STORAGE_SYSTEM_APPS": str(tmp_path / "flatpak"),
           "STORAGE_EXTRAS": str(tmp_path / "extras")}  # fmt: skip
    (tmp_path / "home").mkdir(exist_ok=True)
    done = subprocess.run([STORAGE], env=env, capture_output=True, text=True, check=True)
    return json.loads(done.stdout)


def test_nothing_there_takes_nothing(tmp_path):
    result = measure(tmp_path)
    assert (result["apps"], result["extras"], result["trash"]) == (0, 0, 0)
    assert result["disk"]["total"] >= result["disk"]["free"] > 0
    assert result["home"]["total"] >= result["home"]["used"] >= 0


def test_a_file_linked_twice_counts_once(tmp_path):
    apps = tmp_path / "flatpak"
    (apps / "repo").mkdir(parents=True)
    (apps / "app").mkdir()
    (apps / "repo" / "object").write_bytes(b"x" * 100_000)
    os.link(apps / "repo" / "object", apps / "app" / "file")
    once = measure(tmp_path)["apps"]
    (apps / "other").write_bytes(b"y" * 100_000)
    assert measure(tmp_path)["apps"] - once >= 100_000
    assert once < 200_000


def test_the_trash_is_the_persons(tmp_path):
    trash = tmp_path / "home" / "data" / "Trash" / "files"
    trash.mkdir(parents=True)
    (trash / "old").write_bytes(b"z" * 50_000)
    assert measure(tmp_path)["trash"] >= 50_000
