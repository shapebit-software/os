# The system: every feature of the installed system, at the image's version, as
# Fedora's environments group a desktop's packages. The image installs this
# package last, so that `rpm -q --requires shapebit-system` lists what the OS is
# made of, and dnf would refuse an image that lacks a feature. The installer
# is not here: it is only on the installer medium.

Name:           shapebit-system
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        ShapeBit's system: every feature of the installed system
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        system.tar.gz
BuildArch:      noarch

# Every feature, at this version (packages/; packages/test_units.py checks
# that the list is complete).
Requires:       shapebit-apps = %{version}-%{release}
Requires:       shapebit-assistant = %{version}-%{release}
Requires:       shapebit-boot = %{version}-%{release}
Requires:       shapebit-capture = %{version}-%{release}
Requires:       shapebit-colors = %{version}-%{release}
Requires:       shapebit-dictation = %{version}-%{release}
Requires:       shapebit-downloads = %{version}-%{release}
Requires:       shapebit-extras = %{version}-%{release}
Requires:       shapebit-font = %{version}-%{release}
Requires:       shapebit-homes = %{version}-%{release}
Requires:       shapebit-licenses = %{version}-%{release}
Requires:       shapebit-login = %{version}-%{release}
Requires:       shapebit-network = %{version}-%{release}
Requires:       shapebit-portal = %{version}-%{release}
Requires:       shapebit-release = %{version}-%{release}
Requires:       shapebit-repositories = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Requires:       shapebit-sound = %{version}-%{release}
Requires:       shapebit-splash = %{version}-%{release}
Requires:       shapebit-updates = %{version}-%{release}
Requires:       shapebit-windows = %{version}-%{release}

# What the whole system needs, beyond any one feature.
# The base image has only the C locale; the langpacks add the locales that the
# installer offers.
Requires:       glibc-all-langpacks
# Git and Make, which developing ShapeBit needs on the computer it runs on;
# every other tool is in the development image (development/README.md).
Requires:       git-core
Requires:       make

%description
ShapeBit OS: every feature of the installed system, at the image's version.

%prep
%autosetup -n system

%install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
