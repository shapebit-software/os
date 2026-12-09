# The installer: its interface, backend, command-line client, units, and what it
# runs on, each with the reason for it. Built in every installer medium build
# from the same commit (the installer stage of the Containerfile), never published: its version is
# the image's, and Source0 is this folder as a tarball (images' rpmbuild.sh).

# No debuginfo package: the medium installs every package the build makes, and
# carries none; the binaries are stripped as usual.
%global debug_package %{nil}

Name:           shapebit-installer
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        ShapeBit's installer
# Its interface carries the logo and wordmark, under the brand's terms.
License:        GPL-3.0-or-later AND MIT AND LicenseRef-Brand
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        installer.tar.gz
BuildRequires:  cmake
BuildRequires:  ninja-build
BuildRequires:  gcc-c++
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  libxkbcommon-devel
# The recovery key's QR code (ui/qrcode.h).
BuildRequires:  qrencode-devel
# Its catalogs, compiled into the interface (CMake's qt_add_lrelease).
BuildRequires:  cmake(Qt6LinguistTools)

# cage shows the installer full screen; nothing else of a desktop is needed.
Requires:       cage
# The interface's Qt modules, Wayland platform, and GPU drivers, which rpm's
# library dependencies do not name: Qt loads them as plugins.
Requires:       qt6-qtbase-gui
Requires:       qt6-qtdeclarative
Requires:       qt6-qtwayland
Requires:       mesa-dri-drivers
# The interface's fonts.
Requires:       google-noto-sans-fonts
Requires:       google-noto-sans-mono-fonts
# The interface's colors, the QML module Themes, and its backdrop, Pebbles
# (the QML module Wallpaper), which the OS under the medium has.
Requires:       shapebit-themes = %{version}-%{release}
Requires:       shapebit-wallpaper = %{version}-%{release}

%description
ShapeBit's installer: the full-screen interface, the backend that installs the
system with bootc, installerctl, and their units, presets, user, and D-Bus
policy.

%prep
%autosetup -n installer

%build
# Qt's project setup gives installed binaries an $ORIGIN RUNPATH; in /usr/bin,
# with their libraries in the system's, they need none.
%cmake -G Ninja -DCMAKE_SKIP_INSTALL_RPATH=ON
%cmake_build

%install
%cmake_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license LICENSES/LicenseRef-Brand.txt
%{_bindir}/installer
%{_bindir}/installerctl
%{_prefix}/lib/systemd/system-preset/50-installer.preset
%{_unitdir}/installer-backend.service
%{_unitdir}/installer.service
%{_sysusersdir}/installer.conf
%{_libexecdir}/installer-backend
%{_datadir}/dbus-1/system.d/installer.conf
