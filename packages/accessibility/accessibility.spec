# Accessibility: the screen reader, zoom, filters, the keyboard's and the
# pointer's aids, the on-screen keyboard, and live captions.
# A standard spec: Source0 is this folder as a tarball (images' rpms.sh). The
# compositor's plugin is built against the Hyprland of the image, whose
# version and release the image build gives as hyprland_version
# (images/desktop/Containerfile): a plugin loads only into the Hyprland it was
# built for.

# No debuginfo package: the image carries none.
%global debug_package %{nil}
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
# The plugin's Hyprland, exactly (keys/plugin.cpp).
Requires:       hyprland = %{hyprland_version}
# The screen reader and its voice (screen-reader.service).
Requires:       orca
Requires:       speech-dispatcher
Requires:       speech-dispatcher-espeak-ng
Requires:       espeak-ng
# Clicks of mouse keys and dwell click (compositor.lua); mono audio
# (shell/Accessibility.qml).
Requires:       wlrctl
Requires:       wireplumber

%description
The compositor's plugin, which gives screen readers the keyboard monitor
they use on Wayland and gives sticky, slow, and bounce keys; the color
filters; mouse keys and dwell click; and the screen reader's unit, Orca with
espeak-ng.

%package shell
Summary:        Accessibility in the shell: its settings, on-screen keyboard, captions
License:        GPL-3.0-or-later
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(accessibility)
# Live captions use dictation's speech model (shell/Captions.qml); the
# on-screen keyboard types with wtype, or through Fcitx5 while an input
# method is active, and its helper reads keycaps from xkb (on-screen-keyboard/);
# the captions hear with pw-record. It reads the active keyboard from the
# language extension.
Requires:       shapebit-dictation = %{version}-%{release}
Requires:       shapebit-language-shell = %{version}-%{release}
Requires:       shapebit-input-methods = %{version}-%{release}
Requires:       wtype
Requires:       python3-gobject
Requires:       libxkbcommon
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

%build
%make_build build CXXFLAGS="%{optflags}" LDFLAGS="%{build_ldflags}"

%install
%make_install LIBDIR=%{_libdir}

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_libdir}/desktop/accessibility.so
%{_datadir}/desktop/accessibility/
%{_datadir}/desktop/compositor/shortcuts.d/accessibility.lua
%{_userunitdir}/screen-reader.service

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/desktop/shell/accessibility/
%{_datadir}/desktop/shell/extensions/accessibility.qml
%{_libexecdir}/desktop/on-screen-keyboard
%{_datadir}/desktop/translations/*/accessibility.qm
