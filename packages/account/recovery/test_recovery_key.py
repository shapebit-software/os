"""packages/account/recovery/recovery-key: it finds the key in what homectl
prints, and asks systemd-homed for the password and the key at once."""

import importlib.machinery
import importlib.util
import json

import pytest
from testkit import package_dir

pytestmark = pytest.mark.unit

loader = importlib.machinery.SourceFileLoader("recovery_key", str(package_dir(__file__) / "recovery" / "recovery-key"))
spec = importlib.util.spec_from_loader("recovery_key", loader)
recovery = importlib.util.module_from_spec(spec)
loader.exec_module(recovery)

# As systemd 262's homectl prints a new key.
PRINTED = """A secret recovery key has been generated for this account:

    rbgbdvjl-tvitrrct-lcriblnu-cvkhncfr-etgnhiji-fjdtuthh-ifcdghrl-tdhffrjl

Please save this secret recovery key at a secure location.
"""


def test_the_key_is_found_in_what_homectl_prints():
    assert recovery.key_in(PRINTED) == "rbgbdvjl-tvitrrct-lcriblnu-cvkhncfr-etgnhiji-fjdtuthh-ifcdghrl-tdhffrjl"


def test_without_a_key_nothing_is_found():
    assert recovery.key_in("Operation on home ada failed: Password incorrect") is None
    # Not modhex: letters a key never has.
    assert recovery.key_in("-".join(["abcdefgh"] * 8)) is None


def test_the_secret_holds_every_password():
    assert json.loads(recovery.secret("pass", "key")) == {"password": ["pass", "key"]}
