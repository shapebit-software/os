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

%description
The repositories that packages come from beside Fedora's, turned off on
installed systems, with ShapeBit's key; and dnf's settings.

%prep
%autosetup -n repositories

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_datadir}/dnf5/libdnf.conf.d/50-no-weak-deps.conf
%{_datadir}/dnf5/repos.d/hyprland.repo
%{_datadir}/dnf5/repos.d/third-party.repo
%{_datadir}/dnf5/repos.override.d/50-no-countme.repo
%{_datadir}/pki/rpm-gpg/third-party.asc
