# Repositories: where packages come from, and dnf's settings.
Name:           shapebit-repositories
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Repositories: where packages come from, and dnf's settings
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        repositories.tar.gz
BuildArch:      noarch
BuildRequires:  make

# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
%description
The repositories that packages come from beside Fedora's, turned off on
installed systems, with ShapeBit's key; and dnf's settings.

%prep
%autosetup -n repositories

%install
%make_install

%files
%license LICENSES/MIT.txt
%{_datadir}/dnf5/libdnf.conf.d/50-no-weak-deps.conf
%{_datadir}/dnf5/repos.d/hyprland.repo
%{_datadir}/dnf5/repos.d/shapebit-third-party.repo
%{_datadir}/dnf5/repos.override.d/50-no-countme.repo
%{_datadir}/pki/rpm-gpg/shapebit-third-party.asc
