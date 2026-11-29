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
# Settings > Updates is the shell feature qs.updates.
Requires:       shapebit-shell = %{version}-%{release}

%description
os-update checks for and stages system updates with bootc, on a timer and
when the person asks; the system accepts only updates signed with ShapeBit's
release image key.

%prep
%autosetup -n updates

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%config(noreplace) %{_sysconfdir}/containers/policy.json
%{_prefix}/lib/systemd/system-preset/50-os-update.preset
%{_unitdir}/os-update.timer
%{_unitdir}/os-update@.service
%{_prefix}/lib/tmpfiles.d/os-update.conf
%{_libexecdir}/os-update
%{_datadir}/containers/registries.d/shapebit-os.yaml
%{_datadir}/pki/containers/
%{_datadir}/polkit-1/rules.d/50-os-update.rules
%{_datadir}/desktop/shell/updates/
%{_datadir}/desktop/shell/features/updates.qml
