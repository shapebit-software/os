"""install.sh on fake hosts: their os-release, commands, KVM, and Docker
socket are files of a temporary folder; sudo, git, and python3 only log."""

import os
import pathlib
import shutil
import subprocess

import pytest

pytestmark = pytest.mark.integration

SCRIPT = pathlib.Path(__file__).with_name("install.sh")
# The real tools that install.sh and the fakes use.
REAL = ("dirname", "realpath", "install", "mkdir", "cat", "touch", "id")
FAKE = {
    "sudo": 'echo "sudo $*" >>"$LOG"',
    "systemctl": "",
    "python3": 'echo "python3 $*" >>"$LOG"',
    "docker": "",
    "podman": "",
    "make": "",
    # Clones a checkout; finds one only where dev.py is.
    "git": """if [[ $1 == -C && $3 == rev-parse ]]; then
    [[ -f $2/tools/dev/dev.py ]] && { realpath "$2"; exit 0; }; exit 128
fi
echo "git $*" >>"$LOG"
if [[ $1 == clone ]]; then
    mkdir -p "$3/tools/dev/setup" "$3/packages"; touch "$3/tools/dev/dev.py"; echo launcher >"$3/tools/dev/setup/sbd"
fi""",
}


class Host:
    def __init__(self, tmp, os_release, commands):
        self.tmp, self.home, self.bin = tmp, tmp / "home", tmp / "bin"
        self.home.mkdir()
        self.bin.mkdir()
        for name in REAL:
            (self.bin / name).symlink_to(shutil.which(name))
        for name in ("sudo", *commands):
            (self.bin / name).write_text(f"#!/bin/bash\n{FAKE[name]}\n")
            (self.bin / name).chmod(0o755)
        (tmp / "os-release").write_text(os_release)
        (tmp / "kvm").touch()
        # Rootful Podman's socket, which this user may use.
        (tmp / "podman.sock").touch()
        self.log = tmp / "log"
        self.log.touch()

    def run(self, *args, cwd=None, piped=True, script=SCRIPT):
        env = {"PATH": str(self.bin), "HOME": str(self.home), "USER": "dev", "LOG": str(self.log),
               "OS_RELEASE": str(self.tmp / "os-release"), "KVM": str(self.tmp / "kvm"),
               "DOCKER_SOCKET": str(self.tmp / "docker.sock"), "PODMAN_SOCKET": str(self.tmp / "podman.sock")}
        bash = shutil.which("bash")
        command = [bash, "-s", "--", *args] if piped else [bash, str(script), *args]
        return subprocess.run(command, input=script.read_text() if piped else None, cwd=cwd or self.tmp,
                              env=env, capture_output=True, text=True)

    def logged(self):
        return self.log.read_text().splitlines()


EVERYTHING = ("python3", "git", "make", "podman")


def test_ubuntu_installs_what_it_lacks_clones_and_sets_up(tmp_path):
    host = Host(tmp_path, "ID=ubuntu\nID_LIKE=debian\n", ("python3", "git"))
    result = host.run("--yes")
    assert result.returncode == 0, result.stderr
    clone = host.home / "ShapeBit" / "os"
    assert host.logged() == [
        "sudo apt-get install -y make docker.io",
        f"git clone https://github.com/shapebit-software/os.git {clone}",
        "python3 tools/dev/dev.py setup --yes",
    ]
    assert (host.home / ".local" / "bin" / "sbd").read_text() == "launcher\n"
    assert (host.home / ".config" / "sbd" / "checkout").read_text() == f"{clone}\n"


@pytest.mark.parametrize("os_release, command", [
    ("ID=fedora\n", "sudo dnf install -y"),
    ("ID=endeavouros\nID_LIKE=arch\n", "sudo pacman -S --needed --noconfirm"),
    ('ID=linuxmint\nID_LIKE="ubuntu debian"\n', "sudo apt-get install -y"),
])
def test_each_family_asks_with_its_own_command(tmp_path, os_release, command):
    host = Host(tmp_path, os_release, ("git", "make", "podman"))
    result = host.run()  # no terminal: no
    assert result.returncode == 1
    python = "python" if "arch" in os_release else "python3"
    assert f"Install {python} ({command} {python})? [y/N]" in result.stdout
    assert f"missing: {python}" in result.stderr
    assert host.logged() == []


def test_another_linux_lists_what_it_lacks(tmp_path):
    host = Host(tmp_path, "ID=gentoo\n", ("python3", "make"))
    result = host.run("--yes")
    assert result.returncode == 1
    assert "missing: git docker-or-podman" in result.stderr


def test_shapebit_installs_nothing(tmp_path):
    host = Host(tmp_path, "ID=shapebit\nID_LIKE=fedora\n", EVERYTHING)
    assert host.run("--yes", "elsewhere").returncode == 0
    assert host.logged()[0].startswith(f"git clone https://github.com/shapebit-software/os.git {tmp_path}/elsewhere")


def test_in_a_checkout_it_clones_nothing_and_keeps_the_recorded_checkout(tmp_path):
    host = Host(tmp_path, "ID=fedora\n", EVERYTHING)
    checkout = tmp_path / "work"
    (checkout / "tools" / "dev" / "setup").mkdir(parents=True)
    (checkout / "tools" / "dev" / "dev.py").touch()
    (checkout / "tools" / "dev" / "setup" / "sbd").write_text("launcher\n")
    script = checkout / "tools" / "dev" / "setup" / "install.sh"
    shutil.copy(SCRIPT, script)
    recorded = host.home / ".config" / "sbd" / "checkout"
    recorded.parent.mkdir(parents=True)
    recorded.write_text(f"{tmp_path}\n")

    result = host.run(piped=False, script=script, cwd=host.home)
    assert result.returncode == 0, result.stderr
    assert host.logged() == ["python3 tools/dev/dev.py setup"]
    assert recorded.read_text() == f"{tmp_path}\n"


def test_docker_is_started_and_its_group_joined_then_signing_in_again(tmp_path):
    host = Host(tmp_path, "ID=arch\n", ("python3", "git", "make", "docker", "systemctl"))
    result = host.run("--yes")
    assert result.returncode == 1
    assert host.logged()[1:] == ["sudo systemctl enable --now docker.service", "sudo usermod -aG docker dev"]
    assert "sign in again" in result.stderr


def test_without_kvm_it_says_to_turn_on_virtualization(tmp_path):
    host = Host(tmp_path, "ID=fedora\n", EVERYTHING)
    (tmp_path / "kvm").unlink()
    result = host.run("--yes")
    assert result.returncode == 1 and "turn on virtualization" in result.stderr


def test_kvm_out_of_reach_joins_its_group(tmp_path):
    host = Host(tmp_path, "ID=fedora\n", EVERYTHING)
    os.chmod(tmp_path / "kvm", 0o400)
    result = host.run("--yes")
    assert result.returncode == 1
    assert host.logged()[1:] == ["sudo usermod -aG kvm dev"]


def test_rootful_podman_gives_its_socket_to_this_users_group(tmp_path):
    host = Host(tmp_path, "ID=fedora\n", EVERYTHING)
    (tmp_path / "podman.sock").unlink()
    group = subprocess.run(["id", "-gn"], capture_output=True, text=True, check=True).stdout.strip()
    result = host.run("--yes")
    assert result.returncode == 0, result.stderr
    assert host.logged()[1:] == [
        "sudo mkdir -p /etc/systemd/system/podman.socket.d",
        "sudo tee /etc/systemd/system/podman.socket.d/group.conf",
        "sudo systemctl daemon-reload",
        "sudo systemctl enable podman.socket",
        "sudo systemctl restart podman.socket",
        "python3 tools/dev/dev.py setup --yes",
    ]
    assert f"Let the group {group} use rootful Podman's socket" in result.stdout


def test_podman_is_not_ready_until_its_socket_is_reachable(tmp_path):
    host = Host(tmp_path, "ID=fedora\n", EVERYTHING)
    (tmp_path / "podman.sock").unlink()
    result = host.run()  # no terminal: no
    assert result.returncode == 1 and "not ready" in result.stderr


def test_usable_docker_needs_nothing_of_podman(tmp_path):
    host = Host(tmp_path, "ID=fedora\n", (*EVERYTHING, "docker"))
    (tmp_path / "podman.sock").unlink()
    (tmp_path / "docker.sock").touch()
    assert host.run().returncode == 0
