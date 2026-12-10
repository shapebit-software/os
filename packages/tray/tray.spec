# Background apps: their icons on the bars.
Name:           shapebit-tray
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Background apps: their icons on the bars
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        tray.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(tray)

%description
The icons of the applications running in the background on the shell's
bars (StatusNotifierItem), side by side or stacked, each with its menu.

%prep
%autosetup -n tray

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/
