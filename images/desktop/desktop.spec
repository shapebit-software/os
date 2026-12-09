# The desktop image: what it holds, as Fedora's environments group a
# desktop's packages. The image installs this package last, so that
# `rpm -q --requires shapebit-desktop` lists what the desktop is made of, and
# dnf would refuse an image that lacks a package. A metapackage: it installs
# nothing of its own, so it has no sources.

Name:           shapebit-desktop
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        ShapeBit's desktop: every package of the installed computer
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
BuildArch:      noarch

# Every package, at this version, but the installer, which is the medium's
# (images/desktop/test_composition.py checks that the list is complete).
Requires:       shapebit-about = %{version}-%{release}
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-accessibility = %{version}-%{release}
Requires:       shapebit-accessibility-shell = %{version}-%{release}
Requires:       shapebit-apps = %{version}-%{release}
Requires:       shapebit-assistant = %{version}-%{release}
Requires:       shapebit-assistant-shell = %{version}-%{release}
Requires:       shapebit-boot = %{version}-%{release}
Requires:       shapebit-capture = %{version}-%{release}
Requires:       shapebit-clipboard = %{version}-%{release}
Requires:       shapebit-clock = %{version}-%{release}
Requires:       shapebit-devices = %{version}-%{release}
Requires:       shapebit-dictation = %{version}-%{release}
Requires:       shapebit-dictation-shell = %{version}-%{release}
Requires:       shapebit-downloads = %{version}-%{release}
Requires:       shapebit-downloads-shell = %{version}-%{release}
Requires:       shapebit-extras = %{version}-%{release}
Requires:       shapebit-fonts = %{version}-%{release}
Requires:       shapebit-fonts-shell = %{version}-%{release}
Requires:       shapebit-homes = %{version}-%{release}
Requires:       shapebit-identity = %{version}-%{release}
Requires:       shapebit-input-methods = %{version}-%{release}
Requires:       shapebit-language = %{version}-%{release}
Requires:       shapebit-language-shell = %{version}-%{release}
Requires:       shapebit-licenses = %{version}-%{release}
Requires:       shapebit-licenses-shell = %{version}-%{release}
Requires:       shapebit-lock = %{version}-%{release}
Requires:       shapebit-login = %{version}-%{release}
Requires:       shapebit-network = %{version}-%{release}
Requires:       shapebit-network-shell = %{version}-%{release}
Requires:       shapebit-notifications = %{version}-%{release}
Requires:       shapebit-portal = %{version}-%{release}
Requires:       shapebit-portal-shell = %{version}-%{release}
Requires:       shapebit-recovery = %{version}-%{release}
Requires:       shapebit-recovery-image = %{version}-%{release}
Requires:       shapebit-repositories = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Requires:       shapebit-sound = %{version}-%{release}
Requires:       shapebit-sound-shell = %{version}-%{release}
Requires:       shapebit-speech = %{version}-%{release}
Requires:       shapebit-splash = %{version}-%{release}
Requires:       shapebit-themes = %{version}-%{release}
Requires:       shapebit-themes-shell = %{version}-%{release}
Requires:       shapebit-tray = %{version}-%{release}
Requires:       shapebit-updates = %{version}-%{release}
Requires:       shapebit-updates-shell = %{version}-%{release}
Requires:       shapebit-user-extensions = %{version}-%{release}
Requires:       shapebit-wallpaper = %{version}-%{release}
Requires:       shapebit-wallpaper-shell = %{version}-%{release}
Requires:       shapebit-welcome = %{version}-%{release}
Requires:       shapebit-windows = %{version}-%{release}
Requires:       shapebit-windows-shell = %{version}-%{release}

# What the whole desktop needs, beyond any one package.
# The base image has only the C locale; the langpacks add the locales that
# people choose from.
Requires:       glibc-all-langpacks
# Git and Make, which developing ShapeBit needs on the computer it runs on;
# every other tool is in the development image (tools/README.md).
Requires:       git-core
Requires:       make

%description
ShapeBit OS: every package of the installed computer, at the image's version.

%files
