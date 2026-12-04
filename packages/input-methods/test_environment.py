"""environment.conf reads the same to systemd (environment.d(5)), which takes
quotes, and to a shell that sources it, as the simulator's session does
(tools/dev/simulator/session.sh): unquoted, the ';' of QT_IM_MODULES ended the
shell's line and ran "fcitx" as a command."""

import subprocess

import pytest

from testkit import package_dir

pytestmark = pytest.mark.integration

FILE = package_dir(__file__) / "environment.conf"


def test_a_shell_reads_each_value_whole():
    script = '. "$1" && printf "%s\\n%s" "$QT_IM_MODULES" "$XMODIFIERS"'
    done = subprocess.run(["sh", "-ec", script, "sh", str(FILE)], capture_output=True, text=True)
    assert (done.returncode, done.stderr) == (0, "")
    assert done.stdout.splitlines() == ["wayland;fcitx", "@im=fcitx"]
