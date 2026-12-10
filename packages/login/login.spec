# Login: the login screen, and the secrets it unlocks.
Name:           shapebit-login
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Login: the login screen, and the secrets it unlocks
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        login.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# SDDM is the login screen; it draws with Mesa, and Fedora's presets enable
# sddm.service. Its greeter runs in Hyprland (session/compositor.lua). SDDM needs a
# package that provides a greeter display server; sddm-wayland-generic is the
# smallest, and brings Weston, which the greeter no longer uses.
Requires:       sddm
Requires:       sddm-wayland-generic
Requires:       mesa-dri-drivers
# Secrets (the Secret Service and its portal), unlocked by the login password:
# SDDM's PAM configuration calls pam_oo7 when it is installed.
Requires:       oo7-daemon
Requires:       oo7-portal
Requires:       pam_oo7
# The greeter's colors, the QML module ShapeBit.Themes, and its backdrop, the selected
# person's wallpaper (the QML module ShapeBit.Wallpaper).
Requires:       shapebit-themes = %{version}-%{release}
Requires:       shapebit-wallpaper = %{version}-%{release}

%description
The login screen: SDDM's settings, the compositor its greeter runs in, and
its theme; and the secrets that the login password unlocks.

%prep
%autosetup -n login

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_prefix}/lib/sddm/compositor.lua
%{_prefix}/lib/sddm/sddm.conf.d/10-login.conf
%{_prefix}/lib/tmpfiles.d/shapebit-geoclue.conf
%{_prefix}/lib64/qt6/qml/ShapeBit/Greeter/
%{_datadir}/sddm/themes/shapebit/
