"""packages/apps/flatpak/app: it tells Flatpak's progress; cancelling it stops
the flatpak under way too, so nothing goes on installing unseen, and removes
what that fetched; removals and updates remove what no app uses any more;
and apps come with the translations of every language ShapeBit has."""

import json
import os
import pathlib
import signal
import subprocess
import time
from testkit import package_dir
import pytest

pytestmark = pytest.mark.integration

HERE = package_dir(__file__)
APP = HERE / "flatpak" / "app"

# A flatpak that writes its pid, then installs for a minute; it logs the rest.
FAKE_FLATPAK = """#!/bin/bash
echo "$*" >> "$LOG"
[[ " $* " == *" install "* ]] || exit 0
echo $$ > "$PID_FILE"
exec sleep 60
"""

# Flatpak is told to bring apps' translations in ShapeBit's languages.
LANGUAGES = "--user config --set languages en;zh;es;ar;fr;ru;pt;id;ja;ko;tr;de;it;pl;bg"


def alive(pid):
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    # A zombie is gone, waiting only for its parent.
    return pathlib.Path(f"/proc/{pid}/stat").read_text().split()[2] != "Z"


def test_sigterm_stops_the_flatpak_under_way(tmp_path):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    flatpak = bin_dir / "flatpak"
    flatpak.write_text(FAKE_FLATPAK)
    flatpak.chmod(0o755)
    pid_file = tmp_path / "pid"
    log = tmp_path / "log"
    env = {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}", "PID_FILE": str(pid_file), "LOG": str(log)}
    installer = subprocess.Popen([APP, "install", "org.example.App"], env=env, stdout=subprocess.PIPE, text=True)
    for _ in range(100):
        if pid_file.exists() and pid_file.read_text().strip():
            break
        time.sleep(0.05)
    child = int(pid_file.read_text())
    assert alive(child)

    installer.send_signal(signal.SIGTERM)
    installer.wait(timeout=10)
    for _ in range(100):
        if not alive(child):
            break
        time.sleep(0.05)
    assert not alive(child)
    assert '"done"' not in installer.stdout.read()
    assert log.read_text().splitlines()[-1] == "--user uninstall --unused --noninteractive"


# A flatpak that redraws its progress, as Flatpak does in a terminal, only
# when it is in one.
DRAWING_FLATPAK = r"""#!/bin/bash
[[ " $* " == *" install "* ]] || exit 0
[[ -t 1 ]] || exit 0
printf 'Installing 1/2\xe2\x80\xa6 \e[32m####\e[0m  50%%  1 MB/s\r'
printf 'Installing 1/2\xe2\x80\xa6 \e[32m########\e[0m 100%%  1 MB/s\n'
printf 'Installing 2/2\xe2\x80\xa6 \e[32m####\e[0m  50%%  1 MB/s\r\n'
"""


def test_progress_counts_all_that_flatpak_installs(tmp_path):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "flatpak").write_text(DRAWING_FLATPAK)
    (bin_dir / "flatpak").chmod(0o755)
    env = {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}"}
    result = subprocess.run([APP, "install", "org.example.App"], env=env, capture_output=True, text=True, timeout=30)
    said = [json.loads(line) for line in result.stdout.splitlines()]
    assert [m.get("percent") for m in said if "percent" in m] == [25, 50, 75]
    assert said[-1] == {"done": ["org.example.App"]}


def test_an_update_updates_all_then_removes_what_no_app_uses(tmp_path):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "flatpak").write_text('#!/bin/bash\necho "$*" >> "$LOG"\n')
    (bin_dir / "flatpak").chmod(0o755)
    log = tmp_path / "log"
    env = {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}", "LOG": str(log)}
    result = subprocess.run([APP, "update"], env=env, capture_output=True, text=True, timeout=30)
    assert json.loads(result.stdout.splitlines()[-1]) == {"done": "updated"}
    assert log.read_text().splitlines() == [LANGUAGES, "--user update --noninteractive",
                                            "--user uninstall --unused --noninteractive"]


@pytest.mark.parametrize("theme_fails", [False, True])
def test_apps_bring_the_dark_theme_of_gtk3_apps_which_they_work_without(tmp_path, theme_fails):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    fail = '[[ "$*" == *Gtk3theme* ]] && exit 1\n' if theme_fails else ""
    (bin_dir / "flatpak").write_text(f'#!/bin/bash\necho "$*" >> "$LOG"\n{fail}exit 0\n')
    (bin_dir / "flatpak").chmod(0o755)
    log = tmp_path / "log"
    env = {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}", "LOG": str(log)}
    result = subprocess.run([APP, "install", "org.example.App"], env=env, capture_output=True, text=True, timeout=30)
    assert json.loads(result.stdout.splitlines()[-1]) == {"done": ["org.example.App"]}
    # Apps come with the translations of ShapeBit's languages, whatever the person's language now.
    assert log.read_text().splitlines()[0] == LANGUAGES
    assert log.read_text().splitlines()[-2:] == [
        "--user install --noninteractive --or-update flathub org.example.App",
        "--user install --noninteractive --or-update flathub org.gtk.Gtk3theme.Adwaita-dark//3.22",
    ]


@pytest.mark.parametrize("options", [[], ["--delete-data"]])
def test_a_removal_removes_the_app_with_its_data_if_asked_then_what_no_app_uses(tmp_path, options):
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    (bin_dir / "flatpak").write_text('#!/bin/bash\necho "$*" >> "$LOG"\n')
    (bin_dir / "flatpak").chmod(0o755)
    log = tmp_path / "log"
    env = {**os.environ, "PATH": f"{bin_dir}:{os.environ['PATH']}", "LOG": str(log)}
    result = subprocess.run([APP, "remove", "org.example.App", *options], env=env, capture_output=True, text=True,
                            timeout=30)
    assert [json.loads(line) for line in result.stdout.splitlines()] == [{"step": "Removing"},
                                                                          {"done": "org.example.App"}]
    assert log.read_text().splitlines() == [" ".join(["--user uninstall --noninteractive", *options, "org.example.App"]),
                                            "--user uninstall --unused --noninteractive"]


@pytest.mark.parametrize("args", [[], ["install"], ["install", "--browser", "netscape"], ["remove"],
                                  ["remove", "org.example.App", "--force"], ["apps", "org.example.App"]])
def test_anything_else_is_refused_with_the_usage(args):
    result = subprocess.run([APP, *args], capture_output=True, text=True, timeout=30)
    assert (result.returncode, result.stdout) == (2, "")
    assert result.stderr.startswith("usage: app install")
