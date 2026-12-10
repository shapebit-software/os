# Notifications: the server, the bell, banners, and Do Not Disturb.
Name:           shapebit-notifications
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Notifications: the server, the bell, banners, and Do Not Disturb
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        notifications.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(notifications)
# The times on notifications and Do Not Disturb (qs.clock).
Requires:       shapebit-clock = %{version}-%{release}
# The downloads in its panel and their failures (qs.downloads).
Requires:       shapebit-downloads-shell = %{version}-%{release}

%description
The session's notification server; the bell on the shell's bars, with
its panel of notifications by app and the downloads; the banners; Do Not
Disturb; and what each application's notifications do, in Settings >
Notifications.

%prep
%autosetup -n notifications

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/
