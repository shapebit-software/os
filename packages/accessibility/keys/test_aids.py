"""Sticky, slow, and bounce keys' decisions (aids.cpp): tst_aids.cpp, built
and run, which says each check that fails."""

import shutil
import subprocess

import pytest
from testkit import package_dir

pytestmark = pytest.mark.integration

KEYS = package_dir(__file__) / "keys"


@pytest.mark.skipif(not shutil.which("g++"), reason="needs g++")
def test_the_aids_decide_as_tst_aids_says(tmp_path):
    program = tmp_path / "tst_aids"
    subprocess.run(["g++", "-std=c++23", "-Wall", "-Wextra", "-Werror", "-o", program,
                    KEYS / "tst_aids.cpp", KEYS / "aids.cpp"], check=True)
    result = subprocess.run([program], capture_output=True, text=True, check=False)
    assert result.returncode == 0, result.stdout
