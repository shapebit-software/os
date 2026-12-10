# Homes: each person's encrypted home (systemd-homed).
Name:           shapebit-homes
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Homes: each person's encrypted home (systemd-homed)
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        homes.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
Requires:       python3
# systemd-homed and homectl.
Requires:       systemd-udev

%description
Each person's home is encrypted with their password (systemd-homed), on the
storage the installer chose; the signed-in homes share the disk, and the
system keeps its reserve (home-sizes).

%prep
%autosetup -n homes

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_prefix}/lib/systemd/homed.conf.d/
%{_unitdir}/systemd-homed.service.d/
%{_unitdir}/user@.service.d/10-home-sizes.conf
%{_unitdir}/shapebit-home-sizes.service
%{_unitdir}/shapebit-home-sizes.timer
%{_prefix}/lib/systemd/system-preset/50-home-sizes.preset
%{_prefix}/lib/systemd/system-preset/50-homes.preset
%{_libexecdir}/shapebit/home-sizes
