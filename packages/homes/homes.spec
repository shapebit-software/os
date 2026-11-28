# Homes: each person's encrypted home (systemd-homed).
Name:           shapebit-homes
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Homes: each person's encrypted home (systemd-homed)
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        homes.tar.gz
BuildArch:      noarch
BuildRequires:  make

%description
Each person's home is encrypted with their password (systemd-homed), on the
storage the installer chose.

%prep
%autosetup -n homes

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_prefix}/lib/systemd/homed.conf.d/
%{_unitdir}/systemd-homed.service.d/
