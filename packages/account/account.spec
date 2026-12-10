# The account: the system menu, picture, password, and admin prompt.
Name:           shapebit-account
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The account: the system menu, picture, password, and admin prompt
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        account.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(account)
# Settings > Users: the room for a new home (home-sizes).
Requires:       shapebit-homes = %{version}-%{release}
# The recovery key (shell-extension/recovery-key/RecoveryKey.qml): made by recovery/recovery-key through
# systemd-homed (python3-gobject's D-Bus), which checks a new password first
# as homed does (python3-pwquality), shown as a QR code (qrencode),
# copied (wl-clipboard); offered by Welcome (qs.welcome) and, until made, at
# each sign-in in a notification (qs.notifications).
Requires:       python3-gobject
Requires:       python3-pwquality
Requires:       qrencode
Requires:       wl-clipboard
Requires:       shapebit-welcome = %{version}-%{release}
Requires:       shapebit-notifications = %{version}-%{release}

%description
The system menu on the shell's bars, the way into Settings, with the
power actions; Settings > Account, with the person's picture and
password; and the session's polkit agent, which asks for an
administrator's password.

%prep
%autosetup -n account

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/shapebit/
%{_libexecdir}/shapebit/recovery-key
