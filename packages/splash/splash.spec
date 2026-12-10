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
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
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

%files
%license LICENSES/MIT.txt
%license LICENSES/LicenseRef-Brand.txt
%{_prefix}/lib/bootc/kargs.d/30-splash.toml
%{_unitdir}/sddm.service.d/
%{_datadir}/plymouth/themes/shapebit/
