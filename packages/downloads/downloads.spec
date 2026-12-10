# Downloads: the one queue of what the desktop downloads and installs.
Name:           shapebit-downloads
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Downloads: the one queue of what the desktop downloads and installs
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        downloads.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its helpers' words in the person's language (desktop_translations).
Requires:       shapebit-language = %{version}-%{release}

%description
The one queue of apps, browsers, and extras that the desktop downloads
and installs, which goes on after a logout or restart.

%package shell
Summary:        Downloads in the shell: Settings > Downloads and the queue's state
License:        GPL-3.0-or-later
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(downloads)

%description shell
Settings > Downloads, and the queue's state for the shell, the shell
extension qs.downloads.

%prep
%autosetup -n downloads

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/downloads.service
%{_userunitdir}/graphical-session.target.wants/
%{_libexecdir}/shapebit/
%{_datadir}/shapebit/locale/*/LC_MESSAGES/downloads.mo

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/shapebit/shell/downloads/
%{_datadir}/shapebit/shell/extensions/downloads.qml
%{_datadir}/shapebit/translations/*/downloads.qm
