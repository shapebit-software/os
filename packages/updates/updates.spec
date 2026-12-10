# Updates: os-update, its timer, who may run it, and which updates it accepts.
#
Name:           shapebit-updates
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Updates: os-update, its timer, and which updates it accepts
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        updates.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# os-update checks the update metadata that names the release with The Update
# Framework's client, and its signatures with cryptography (both ShapeBit's
# own builds: third-party/python-tuf/, third-party/python-securesystemslib/).
Requires:       python3-tuf
Requires:       python3-securesystemslib >= 1.6.0
Requires:       python3-cryptography >= 48
# The image's version label, when it follows a tag instead.
Requires:       skopeo
# The handovers to a new PCR key: the slot's key (cryptsetup), the one-shot
# boot entry (bootctl, in systemd).
Requires:       cryptsetup
Requires:       systemd
# Firmware updates, which Settings lists and installs (Firmware.qml).
Requires:       fwupd
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist

%description
os-update checks for and stages system updates with bootc, on a timer and
when the person asks: the release that ShapeBit's signed update metadata
names, by digest.

%package shell
Summary:        Updates in the shell: Settings > Updates
License:        GPL-3.0-or-later AND MIT
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(updates)
# The system's version (qs.account), which About shows, and dates as the
# person reads them (qs.clock).
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-clock = %{version}-%{release}

%description shell
Settings > Updates, which shows what os-update did and offers to
restart into a new version, the shell extension qs.updates.

%prep
%autosetup -n updates

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_prefix}/lib/systemd/system-preset/50-os-update.preset
%{_unitdir}/shapebit-os-update.timer
%{_unitdir}/shapebit-os-update@.service
%{_unitdir}/shapebit-os-rollback.service
%{_prefix}/lib/tmpfiles.d/shapebit-os-update.conf
%{_libexecdir}/shapebit/os-update
%{_datadir}/shapebit/os-update/
%{_datadir}/polkit-1/rules.d/50-os-update.rules

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/shell/updates/
%{_datadir}/shapebit/shell/extensions/updates.qml
%{_datadir}/shapebit/translations/*/updates.qm
