# Clipboard: copied text, kept after the application it came from closes.
Name:           shapebit-clipboard
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Clipboard: copied text, kept after the application it came from closes
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        clipboard.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# clipman keeps the last copy, which wl-paste hands it (shapebit-clipboard.service).
Requires:       clipman
Requires:       wl-clipboard

%description
Copied text outlives the application it came from: clipman keeps the last
copy, in the runtime directory only, and offers it again once that
application closes.

%prep
%autosetup -n clipboard

%install
%make_install

%files
%license LICENSES/MIT.txt
%{_userunitdir}/shapebit-clipboard.service
%{_userunitdir}/graphical-session.target.wants/
