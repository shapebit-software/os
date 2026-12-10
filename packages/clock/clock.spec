# The clock: the time on the bars, how times and dates read, and the time zone.
Name:           shapebit-clock
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The clock: the time on the bars, how times and dates read, and the time zone
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        clock.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(clock)
# Its settings are rows of Settings > Language & Region, the language's.
Requires:       shapebit-language-shell = %{version}-%{release}

%description
The clock on the shell's bars, how times and dates read across the
desktop, and the time's rows in Settings > Language & Region, which set
the system's time zone and whether it takes the time from the network.

%prep
%autosetup -n clock

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/
