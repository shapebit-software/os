# The lock screen, and what happens while the computer is idle.
Name:           shapebit-lock
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The lock screen, and what happens while the computer is idle
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        lock.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(lock)
Requires:       shapebit-themes = %{version}-%{release}
# The parts it shares with the login screen (Greeter).
Requires:       shapebit-login = %{version}-%{release}
# The person's name and picture (qs.account), the time (qs.clock), the input language (qs.language), the notifications (qs.notifications), and the wallpaper (qs.wallpaper) on the lock screen.
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-clock = %{version}-%{release}
Requires:       shapebit-language-shell = %{version}-%{release}
Requires:       shapebit-notifications = %{version}-%{release}
Requires:       shapebit-wallpaper-shell = %{version}-%{release}
# Idle time, the lock screen, and sleep (shell-extension/Idle.qml).
Requires:       hypridle

%description
The lock screen, which locks the session and checks the password to
unlock it, and hypridle, which locks it and turns the screens off while
the computer is idle, as Settings > Account says, and locks it before
the computer sleeps.

%prep
%autosetup -n lock

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/
