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

%description
The one queue of apps, browsers, and extras that the desktop downloads and
installs, which goes on after a logout or restart.

%prep
%autosetup -n downloads

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/downloads.service
%{_userunitdir}/graphical-session.target.wants/
%{_libexecdir}/desktop/
