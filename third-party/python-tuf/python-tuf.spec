# python-tuf, The Update Framework's reference implementation: os-update checks
# the release that ShapeBit names with its client, and the release side signs
# that metadata with it (packages/updates, release/metadata). Fedora doesn't
# package it. Built and published by `dev external build`
# (tools/dev/external/external.py) (packages/repositories/README.md).

Name:           python-tuf
Version:        7.0.1
Release:        1%{?dist}
Summary:        The Update Framework's reference implementation
License:        Apache-2.0 OR MIT
URL:            https://theupdateframework.io
Source0:        https://files.pythonhosted.org/packages/source/t/tuf/tuf-%{version}.tar.gz
BuildArch:      noarch
BuildRequires:  python3-devel
# What %%pyproject_buildrequires finds in a second pass, which `dev external
# build` doesn't take.
BuildRequires:  python3dist(hatchling)

%global _description %{expand:
The Update Framework (TUF) secures software updates: signed, expiring
metadata says which files are current, so that clients refuse old,
replayed, or tampered ones even when a server or a key is compromised. This
is its reference implementation: the metadata API and the client.}

%description %_description

%package -n     python3-tuf
Summary:        %{summary}

%description -n python3-tuf %_description

%prep
%autosetup -n tuf-%{version}
# Upstream pins one exact version of hatchling; any recent one builds it.
sed -i 's/"hatchling==[0-9.]*"/"hatchling"/' pyproject.toml

%generate_buildrequires
# Not its runtime requirements: securesystemslib is ShapeBit's own build, not
# in Fedora's repositories, which the build uses.
%pyproject_buildrequires -R

%build
%pyproject_wheel

%install
%pyproject_install
%pyproject_save_files -l tuf

%check
# Only the top-level module, which needs neither securesystemslib nor urllib3.
%pyproject_check_import -t

%files -n python3-tuf -f %{pyproject_files}
%doc README.md
