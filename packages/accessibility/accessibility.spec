# Accessibility: the screen reader, zoom, filters, the keyboard's and the
# pointer's aids, the on-screen keyboard, and live captions.
# A standard spec: Source0 is this folder as a tarball (images' rpms.sh). The
# compositor's plugin is built against the Hyprland of the image, whose
# version and release the image build gives as hyprland_version
# (images/desktop/Containerfile): a plugin loads only into the Hyprland it was
# built for. The on-screen keyboard's helper is built with Fedora's cargo
# macros, offline, with Fedora's crates.

# No debuginfo package: the image carries none.
%global debug_package %{nil}
# The licenses of the crates the helper is built from, which Fedora's cargo
# license summary prints in the build; tools/dev's test_cargo.py checks that
# this is them.
%global crates_license (Apache-2.0 OR Apache-2.0 WITH LLVM-exception OR MIT) AND (Apache-2.0 OR MIT OR Zlib) AND (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND LGPL-3.0-or-later AND MIT AND Unicode-3.0
# Away from an image build, as when a spec is only read.
%{!?hyprland_version:%global hyprland_version 0}

Name:           shapebit-accessibility
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Accessibility: screen reader, zoom, filters, keyboard and pointer aids
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        accessibility.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
BuildRequires:  gcc-c++
BuildRequires:  pkgconf-pkg-config
BuildRequires:  hyprland-devel = %{hyprland_version}
BuildRequires:  sdbus-cpp-devel
BuildRequires:  libxkbcommon-devel
BuildRequires:  pixman-devel
BuildRequires:  libdrm-devel
BuildRequires:  lua-devel
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-serde+default-devel
BuildRequires:  rust-serde_json+default-devel
BuildRequires:  rust-xkbcommon-devel
BuildRequires:  rust-zbus-devel
BuildRequires:  rust-zbus+default-rt-devel
BuildRequires:  rust-zbus+service-devel
# ShapeBit's own crate, which the image build installs first
# (packages/plumbing), and its crates.
BuildRequires:  shapebit-plumbing
BuildRequires:  rust-libc+default-devel
# The plugin's Hyprland, exactly (keys/plugin.cpp).
Requires:       hyprland = %{hyprland_version}
# The screen reader and its voice (shapebit-screen-reader.service).
Requires:       orca
Requires:       speech-dispatcher
Requires:       speech-dispatcher-espeak-ng
Requires:       espeak-ng
# Clicks of mouse keys and dwell click (compositor/compositor.lua); mono audio
# (shell-extension/Accessibility.qml).
Requires:       wlrctl
Requires:       wireplumber

%description
The compositor's plugin, which gives screen readers the keyboard monitor
they use on Wayland and gives sticky, slow, and bounce keys; the color
filters; mouse keys and dwell click; and the screen reader's unit, Orca with
espeak-ng.

%package shell
Summary:        Accessibility in the shell: its settings, on-screen keyboard, captions
# The helper is built from crates (on-screen-keyboard/).
License:        GPL-3.0-or-later AND %{crates_license}
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(accessibility)
# Live captions use the speech model (shell-extension/Captions.qml); the
# on-screen keyboard types with wtype, or through Fcitx5 while an input
# method is active, and its helper reads keycaps from xkb (on-screen-keyboard/);
# the captions hear with pw-record. It reads the active keyboard from the
# language extension.
Requires:       shapebit-speech = %{version}-%{release}
Requires:       shapebit-language-shell = %{version}-%{release}
Requires:       shapebit-input-methods = %{version}-%{release}
Requires:       wtype
Requires:       xkeyboard-config
Requires:       pipewire-utils
Requires:       glib2

%description shell
Settings > Accessibility, its quick switches on the system bar, the
on-screen keyboard, the screen's flash, dwell click's ring, and live
captions, the shell extension qs.accessibility: apart, so that the
installer's medium can keep the screen reader without the shell.

%prep
%autosetup -n accessibility
%cargo_prep

%build
%make_build plugin CXXFLAGS="%{optflags}" LDFLAGS="%{build_ldflags}"
%cargo_build
%{cargo_license_summary}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM.
%cargo_vendor_manifest

%install
%make_install LIBDIR=%{_libdir} PROGRAMS=target/rpm
# Each crate's license texts, which their licenses require to ship with the
# program, from Fedora's registry, in crates/, which %files lists as license
# texts: rpm puts them, with the crates' list, in the package's own folder.
licenses=crates
while read -r name version; do
  crate=$name-${version#v}
  texts=$(find %{cargo_registry}/$crate -maxdepth 1 -type f \( -iname 'licen[cs]e*' -o -iname 'unlicen[cs]e*' \
    -o -iname 'copying*' -o -iname 'notice*' \))
  if [ -z "$texts" ]; then echo "error: the crate $crate has no license text" >&2; exit 1; fi
  install -Dm644 -t $licenses/$crate $texts
done <cargo-vendor.txt

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_libdir}/shapebit/accessibility.so
%{_datadir}/shapebit/accessibility/
%{_datadir}/shapebit/compositor/shortcuts.d/accessibility.lua
%{_userunitdir}/shapebit-screen-reader.service

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/LGPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license cargo-vendor.txt
%license crates/*
%{_datadir}/shapebit/shell/accessibility/
%{_datadir}/shapebit/shell/extensions/accessibility.qml
%{_libexecdir}/shapebit/on-screen-keyboard
%{_datadir}/shapebit/translations/*/accessibility.qm
