# Colors: the system's colors, and the QML module made from them.
# A standard spec: Source0 is this folder as a tarball, with the texts of the
# licenses that License names in LICENSES/ (images' rpmbuild.sh makes it in
# the image build). Without image_version, its version is 0.

Name:           shapebit-colors
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Colors: the system's colors, and the QML module made from them
License:        LGPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        colors.tar.gz
BuildArch:      noarch
BuildRequires:  make

%description
The system's colors (colors.toml), and Colors, the QML module made from them,
which the shell, the login screen, and the installer use.

%prep
%autosetup -n colors

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/LGPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-LGPL-3.0-or-later.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-LGPL-3.0-or-later.txt
%{_datadir}/colors/
%{_prefix}/lib64/qt6/qml/Colors/
