"""packages/recovery/entry/recovery-entry: the image is copied to the ESP's
EFI/Linux only when it differs, and never left half-written."""

import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

SCRIPT = package_dir(__file__) / "entry" / "recovery-entry"


def test_the_image_is_placed_and_replaced_only_when_it_changed(tmp_path):
    image, esp = tmp_path / "recovery.efi", tmp_path / "esp"
    image.write_bytes(b"one")
    esp.mkdir()
    run = lambda: subprocess.run([SCRIPT, esp], env={"IMAGE": str(image), "PATH": "/usr/bin"},  # noqa: E731
                                 capture_output=True, text=True, check=True).stdout
    assert "Placed" in run()
    assert (esp / "EFI/Linux/recovery.efi").read_bytes() == b"one"
    assert run() == ""
    image.write_bytes(b"two")
    assert "Placed" in run()
    assert sorted(p.name for p in (esp / "EFI/Linux").iterdir()) == ["recovery.efi"]
    assert (esp / "EFI/Linux/recovery.efi").read_bytes() == b"two"
