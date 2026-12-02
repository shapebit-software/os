"""make setup's decisions and the sbd launcher, without touching this computer."""

import importlib.machinery
import importlib.util
import pathlib

from testkit import package_dir

import setup

loader = importlib.machinery.SourceFileLoader("launcher", str(pathlib.Path(__file__).with_name("sbd")))
spec = importlib.util.spec_from_loader("launcher", loader)
launcher = importlib.util.module_from_spec(spec)
loader.exec_module(launcher)

ROOT = package_dir(__file__).parents[1]


def tools(*present):
    return lambda name: f"/usr/bin/{name}" if name in present else None


def test_engine_in_the_environment_wins():
    assert setup.engine({"ENGINE": "podman"}, tools("docker"), lambda _: True)[0] == "podman"


def test_docker_when_this_user_may_use_its_socket():
    assert setup.engine({}, tools("docker", "podman"), lambda _: True)[0] == "docker"


def test_rootful_podman_when_docker_is_out_of_reach():
    assert setup.engine({}, tools("docker", "podman"), lambda _: False)[0] == "sudo podman"


def test_docker_out_of_reach_alone_says_how_to_reach_it():
    chosen, why = setup.engine({}, tools("docker"), lambda _: False)
    assert chosen is None and "group docker" in why


def test_no_engine_says_what_to_install():
    assert setup.engine({}, tools(), lambda _: False) == (None, "install Docker or Podman (README.md#requirements)")


def test_local_settings_replace_only_the_engine():
    once = setup.local_settings("", "docker")
    assert once == f"{setup.HEADER}\nENGINE ?= docker\n"
    again = setup.local_settings(once + "DEVICES ?= camera\n", "sudo podman")
    assert again == f"{setup.HEADER}\nDEVICES ?= camera\nENGINE ?= sudo podman\n"
    # A header that an older setup wrote goes too.
    older = "# This computer's settings, which an older setup wrote.\nENGINE ?= docker\n"
    assert setup.local_settings(older, "docker") == f"{setup.HEADER}\nENGINE ?= docker\n"


def test_the_launcher_finds_its_checkout_from_any_folder_in_it():
    assert launcher.checkout(ROOT / "packages" / "shell" / "quickshell") == ROOT
    assert launcher.checkout(pathlib.Path("/")) is None


def test_outside_a_checkout_the_launcher_takes_the_recorded_one(tmp_path):
    assert launcher.default({"HOME": str(tmp_path)}) is None
    (tmp_path / "sbd").mkdir()
    (tmp_path / "sbd" / "checkout").write_text(f"{ROOT}\n")
    assert launcher.default({"HOME": "/nowhere", "XDG_CONFIG_HOME": str(tmp_path)}) == ROOT
    (tmp_path / "sbd" / "checkout").write_text("/gone\n")
    assert launcher.default({"XDG_CONFIG_HOME": str(tmp_path)}) is None


def test_the_launcher_runs_make_in_the_checkout():
    quiet = ["make", "--no-print-directory", "-s", "-C", str(ROOT)]
    assert launcher.command(ROOT, ["vm", "DEVICES="]) == [*quiet, "vm", "DEVICES="]
    assert launcher.command(ROOT, []) == [*quiet, "help"]
