# The installer: its interface, backend, command-line client, units, and what it
# runs on, each with the reason for it. Built in every installer medium build
# from the same commit (the installer stage of the Containerfile), never published: its version is
# the image's, and Source0 is this folder as a tarball (images' rpmbuild.sh).

# No debuginfo package: the medium installs every package the build makes, and
# carries none; the binaries are stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the backend and installerctl are built from,
# which Fedora's cargo license summary prints in the build; tools/dev's
# test_cargo.py checks that this is them.
%global crates_license (Apache-2.0 OR Apache-2.0 WITH LLVM-exception OR MIT) AND (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND MIT AND Unicode-3.0 AND Unicode-DFS-2016

Name:           shapebit-installer
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        ShapeBit's installer
# Its interface carries the logo and wordmark, under the brand's terms.
License:        GPL-3.0-or-later AND MIT AND LicenseRef-Brand AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        installer.tar.gz
BuildRequires:  cmake
# The backend and installerctl: Rust, built offline with Fedora's crates.
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
BuildRequires:  rust-async-channel+default-devel
BuildRequires:  rust-futures-lite+default-devel
BuildRequires:  rust-libc+default-devel
BuildRequires:  rust-regex+std-devel
BuildRequires:  rust-serde+default-devel
BuildRequires:  rust-serde_json+default-devel
BuildRequires:  rust-zbus-devel
BuildRequires:  rust-zbus+default-rt-devel
BuildRequires:  rust-zbus+service-devel
# The interface: Qt.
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
# The interface's colors, the QML module ShapeBit.Themes, and its backdrop, Pebbles
# (the QML module ShapeBit.Wallpaper), which the OS under the medium has.
Requires:       shapebit-themes = %{version}-%{release}
Requires:       shapebit-wallpaper = %{version}-%{release}
# What the backend runs on the installed disk's ESP: the shim (esp-shim) and
# the recovery image's boot entry (recovery-entry).
Requires:       shapebit-boot = %{version}-%{release}
Requires:       shapebit-recovery = %{version}-%{release}

%description
ShapeBit's installer: the full-screen interface, the backend that installs the
system with bootc, installerctl, and their units, presets, user, and D-Bus
policy.

%prep
%autosetup -n installer
%cargo_prep

%build
%cargo_build
%{cargo_license_summary}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM.
%cargo_vendor_manifest
# Qt's project setup gives installed binaries an $ORIGIN RUNPATH; in /usr/bin,
# with their libraries in the system's, they need none.
%cmake -G Ninja -DCMAKE_SKIP_INSTALL_RPATH=ON -DRUST_PROGRAMS=$PWD/target/rpm
%cmake_build

%install
%cmake_install
# Each crate's license texts, which their licenses require to ship with the
# programs, from Fedora's registry, in crates/, which %files lists as license
# texts: rpm puts them, with the crates' list, in the package's own folder.
while read -r name version; do
  crate=$name-${version#v}
  texts=$(find %{cargo_registry}/$crate -maxdepth 1 -type f \( -iname 'licen[cs]e*' -o -iname 'unlicen[cs]e*' \
    -o -iname 'copying*' -o -iname 'notice*' \))
  if [ -z "$texts" ]; then echo "error: the crate $crate has no license text" >&2; exit 1; fi
  install -Dm644 -t crates/$crate $texts
done <cargo-vendor.txt

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license LICENSES/LicenseRef-Brand.txt
%license cargo-vendor.txt
%license crates/*
%{_bindir}/shapebit-installer
%{_bindir}/shapebit-installerctl
%{_prefix}/lib/systemd/system-preset/50-installer.preset
%{_unitdir}/shapebit-installer-backend.service
%{_unitdir}/shapebit-installer.service
%{_sysusersdir}/shapebit-installer.conf
%{_libexecdir}/shapebit/installer-backend
%{_datadir}/dbus-1/system.d/software.shapebit.Installer.conf
