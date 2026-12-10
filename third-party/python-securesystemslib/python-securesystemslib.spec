# securesystemslib, the keys and signatures that python-tuf checks update
# metadata with (packages/updates). Fedora doesn't package it. Built and
# published by `dev external build` (tools/dev/external/external.py)
# (packages/repositories/README.md).

Name:           python-securesystemslib
Version:        1.6.0
Release:        1%{?dist}
Summary:        Keys and signatures for The Update Framework and in-toto
# securesystemslib: MIT; its vendored pure-Python Ed25519: CC0-1.0
License:        MIT AND CC0-1.0
URL:            https://github.com/secure-systems-lab/securesystemslib
Source0:        https://files.pythonhosted.org/packages/source/s/securesystemslib/securesystemslib-%{version}.tar.gz
BuildArch:      noarch
BuildRequires:  python3-devel
# What %%pyproject_buildrequires finds in two passes, which `dev external build`
# resolves in one.
BuildRequires:  python3dist(hatchling)
BuildRequires:  python3dist(cryptography) >= 48

%global _description %{expand:
securesystemslib provides keys, signers and signature checks with a common
interface, for The Update Framework (TUF) and in-toto.}

%description %_description

%package -n     python3-securesystemslib
Summary:        %{summary}
# Its pure-Python Ed25519, pyca/ed25519 at commit aab70bc, which it uses when
# cryptography is missing.
Provides:       bundled(python3dist(ed25519)) = 0^gitaab70bc

%description -n python3-securesystemslib %_description

# Keys from files and the Ed25519, ECDSA and RSA signatures they make,
# through cryptography.
%pyproject_extras_subpkg -n python3-securesystemslib crypto

%prep
%autosetup -n securesystemslib-%{version}
# Upstream pins one exact version of hatchling; any recent one builds it.
sed -i 's/"hatchling==[0-9.]*"/"hatchling"/' pyproject.toml
# A file of its vendored copy's Git checkout, which hatchling would install.
rm securesystemslib/_vendor/ed25519/.gitignore

%generate_buildrequires
%pyproject_buildrequires -x crypto

%build
%pyproject_wheel

%install
%pyproject_install
%pyproject_save_files -l securesystemslib

%check
# Its public modules; not the private signers of cloud key services and
# devices, which need libraries Fedora lacks.
%pyproject_check_import

%files -n python3-securesystemslib -f %{pyproject_files}
%license securesystemslib/_vendor/ed25519/LICENSE
%doc README.md
