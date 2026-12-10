"""keys.sh: the Secure Boot CA, which people enroll and which may only issue
keys, and the key it issues, which signs; a new key from the same CA; and
the fingerprint of the release CA in the guide, as MokManager shows it."""

import hashlib
import os
import pathlib
import subprocess

import pytest
from cryptography import x509
from cryptography.hazmat.primitives.serialization import Encoding
from cryptography.x509.oid import ExtendedKeyUsageOID


HERE = pathlib.Path(__file__).parent
ROOT = HERE.parent.parent
COMMITTED = HERE / "release-secureboot-ca.crt"
PLACEHOLDER = "The fingerprint is published here with the first beta."


def keys(directory, *args):
    return subprocess.run([HERE / "keys.sh", *args], env=os.environ | {"KEYS_DIR": str(directory), "SIGNING_KEY": "dev"},
                          check=True, capture_output=True, text=True)


def certificate(path):
    return x509.load_pem_x509_certificate(path.read_bytes())


@pytest.mark.integration
def test_the_ca_only_issues_keys_and_the_key_it_issued_only_signs_code(tmp_path):
    keys(tmp_path)
    ca, key = certificate(tmp_path / "dev-secureboot-ca.crt"), certificate(tmp_path / "dev-secureboot.crt")
    usage = ca.extensions.get_extension_for_class(x509.KeyUsage).value
    assert ca.extensions.get_extension_for_class(x509.BasicConstraints).value.ca
    # digitalSignature keeps it out of the kernel's .machine keyring, which
    # trusts kernel modules (CONFIG_INTEGRITY_CA_MACHINE_KEYRING_MAX).
    assert usage.key_cert_sign and usage.digital_signature
    assert key.issuer == ca.subject
    key.verify_directly_issued_by(ca)
    assert not key.extensions.get_extension_for_class(x509.BasicConstraints).value.ca
    assert key.extensions.get_extension_for_class(x509.ExtendedKeyUsage).value == \
        x509.ExtendedKeyUsage([ExtendedKeyUsageOID.CODE_SIGNING])


@pytest.mark.integration
def test_a_new_key_comes_from_the_same_ca_and_the_old_one_is_kept(tmp_path):
    keys(tmp_path)
    before = (tmp_path / "dev-secureboot.crt").read_bytes()
    keys(tmp_path, "--renew-secureboot")
    assert (tmp_path / "dev-secureboot-previous.crt").read_bytes() == before
    certificate(tmp_path / "dev-secureboot.crt").verify_directly_issued_by(certificate(tmp_path / "dev-secureboot-ca.crt"))
    with pytest.raises(subprocess.CalledProcessError):
        keys(tmp_path, "--renew-secureboot")


@pytest.mark.integration
def test_a_development_key_from_before_the_ca_is_replaced(tmp_path):
    subprocess.run(["openssl", "req", "-quiet", "-new", "-x509", "-newkey", "rsa:2048", "-noenc", "-days", "1",
                    "-subj", "/CN=old/", "-keyout", tmp_path / "dev-secureboot.key", "-out", tmp_path / "dev-secureboot.crt"],
                   check=True, capture_output=True)
    keys(tmp_path)
    assert certificate(tmp_path / "dev-secureboot.crt").issuer == certificate(tmp_path / "dev-secureboot-ca.crt").subject


def mokmanager_fingerprint(path):
    """The SHA-1 of the certificate, as MokManager's [Fingerprint] shows it."""
    digest = hashlib.sha1(certificate(path).public_bytes(Encoding.DER)).hexdigest().upper()
    pairs = [digest[i:i + 2] for i in range(0, 40, 2)]
    return f"{' '.join(pairs[:10])}\n{' '.join(pairs[10:])}"


@pytest.mark.unit
def test_the_guide_shows_the_release_cas_fingerprint():
    guide = (ROOT / "guide/Install.md").read_text()
    if COMMITTED.exists():
        lines = [line.strip() for line in guide.splitlines()]
        assert all(line in lines for line in mokmanager_fingerprint(COMMITTED).splitlines())
        assert PLACEHOLDER not in guide
    else:
        assert PLACEHOLDER in guide
