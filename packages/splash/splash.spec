# Splash: the boot splash, and its hand-off to the login screen.
Name:           shapebit-splash
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Splash: the boot splash, and its hand-off to the login screen
# Configuration; the watermark is the logo, under the brand's terms.
License:        MIT AND LicenseRef-Brand
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        splash.tar.gz
BuildArch:      noarch
BuildRequires:  make
BuildRequires:  plymouth-theme-spinner
# The theme takes its images from Fedora's spinner theme, by links that this
# package makes.
Requires:       plymouth-theme-spinner

%description
ShapeBit's boot splash (Plymouth), on the images of Fedora's spinner theme,
and its hand-off to the login screen without a black frame.

%prep
%autosetup -n splash

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt
install -Dm644 LICENSES/LicenseRef-Brand.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-Brand.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%license %{_datadir}/licenses/shapebit/LICENSE-Brand.txt
%{_prefix}/lib/bootc/kargs.d/30-splash.toml
%{_unitdir}/sddm.service.d/
%{_datadir}/plymouth/themes/boot/
