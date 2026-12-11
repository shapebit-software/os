"""Test system test selection and ordering in a separate pytest run."""

import textwrap

import pytest

from testkit import package_dir

pytestmark = pytest.mark.integration

# The repository's root, where the package testkit is.
SOURCE = package_dir(__file__).parent
# testkit.system runs the machines (machines.py, beside it).
TESTS = {
    "tests/system/test_a_rollback.py": 'import pytest\npytestmark = pytest.mark.system_update(when="after")\n'
                                       "def test_rollback():\n    pass\n",
    "tests/system/test_b_services.py": "import pytest\npytestmark = pytest.mark.system_installed\n"
                                       "def test_services():\n    pass\n",
    "tests/system/test_c_reboots.py": "import pytest\npytestmark = pytest.mark.system_installed(update=False)\n"
                                      "def test_reboots():\n    pass\n",
    "tests/system/test_d_to_next.py": 'import pytest\npytestmark = pytest.mark.system_update(when="before")\n'
                                      "def test_to_next():\n    pass\n",
    "tests/system/test_e_handover.py": "import pytest\n"
                                      "pytestmark = pytest.mark.system_installed(update=False, development_keys=True)\n"
                                      "def test_handover():\n    pass\n",
}


def collected(pytester, monkeypatch, *args):
    monkeypatch.setenv("PYTHONPATH", str(SOURCE))
    pytester.makeini(textwrap.dedent("""\
        [pytest]
        addopts = --import-mode=importlib -p testkit.plugin -p testkit.system -p no:pytest11.testinfra
          -p no:cacheprovider
        markers =
            system_installed: x
            system_image: x
            system_medium: x
            system_update: x
        """))
    for name, code in TESTS.items():
        (pytester.path / name).parent.mkdir(parents=True, exist_ok=True)
        (pytester.path / name).write_text(code)
    result = pytester.runpytest_subprocess("--collect-only", "-q", *args)
    return [line.split("::")[1] for line in result.stdout.lines if "::" in line]


def test_the_update_test_runs_its_own_around_the_installed_systems_but_the_reboots(pytester, monkeypatch):
    assert collected(pytester, monkeypatch, "--next=next.tar") == ["test_to_next", "test_services", "test_rollback"]


def test_without_an_update_every_test_keeps_its_place(pytester, monkeypatch):
    monkeypatch.setenv("SIGNING_KEY", "dev")
    assert collected(pytester, monkeypatch, "-m", "system_installed") == [
        "test_services", "test_reboots", "test_handover",
    ]


def test_release_install_runs_without_development_keys(pytester, monkeypatch):
    monkeypatch.setenv("SIGNING_KEY", "release")
    assert collected(pytester, monkeypatch, "-m", "system_installed") == ["test_services", "test_reboots"]
