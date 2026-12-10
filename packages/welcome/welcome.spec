# Welcome: the first steps of the desktop, with what extensions add.
Name:           shapebit-welcome
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Welcome: the first steps of the desktop, with what extensions add
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        welcome.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(welcome)
# What the steps chose goes through the one queue of downloads (qs.downloads); the reminder is a notification (qs.notifications).
Requires:       shapebit-downloads-shell = %{version}-%{release}
Requires:       shapebit-notifications = %{version}-%{release}

%description
Welcome, which opens with the first session until it is finished or
skipped: the steps that extensions add, such as the network, the
browser, and apps, then installing what they chose through the one queue
of downloads, and the ways around the desktop.

%prep
%autosetup -n welcome

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/
