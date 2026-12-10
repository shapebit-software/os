# About: what the computer is and runs, its storage, and its security.
Name:           shapebit-about
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        About: what the computer is and runs, its storage, and its security
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        about.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(about)
# The system's version (qs.account), as Updates says it (qs.updates).
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-updates-shell = %{version}-%{release}
# The room the homes have left (home-sizes), which it warns of in a
# notification (qs.notifications).
Requires:       shapebit-homes = %{version}-%{release}
Requires:       shapebit-notifications = %{version}-%{release}
# A new recovery key for the disk: made by boot's computer-key through
# pkexec (polkit), shown as the account's recovery key is (qs.account).
Requires:       shapebit-boot = %{version}-%{release}
Requires:       polkit
# What it reads (shell-extension/About.qml): the processor (lscpu), the graphics
# (lspci), Secure Boot (mokutil), the name and the home (hostnamectl,
# homectl); what it does: copies the details (wl-copy) and empties the
# trash (gio); and the storage helper (storage/storage).
Requires:       util-linux
Requires:       pciutils
Requires:       mokutil
Requires:       systemd
Requires:       wl-clipboard
Requires:       glib2
Requires:       python3

%description
Settings > About: the computer's name, model, processor, memory, and
graphics, the system's version, how it is kept safe, and what uses its
storage.

%prep
%autosetup -n about

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%{_libexecdir}/shapebit/storage
%{_datadir}/shapebit/
