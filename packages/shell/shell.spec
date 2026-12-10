# The shell: the frame that extensions add to, with its bars and Settings.
Name:           shapebit-shell
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The shell: the frame that extensions add to, with its bars and Settings
License:        GPL-3.0-or-later AND MIT AND CC-BY-SA-4.0
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        shell.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The shell, its colors (the QML module ShapeBit.Themes), and its words in the
# person's language (the QML module ShapeBit.Translations).
Requires:       quickshell
Requires:       shapebit-themes = %{version}-%{release}
Requires:       shapebit-language = %{version}-%{release}
# The fonts its roles, system-ui and monospace, name.
Requires:       shapebit-fonts = %{version}-%{release}

%description
The Quickshell shell, the frame that extensions add to: the bars with
their items and panels, the hot corner, Settings, the list of keyboard
shortcuts, and the settings' store. See README.md.

%prep
%autosetup -n shell

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license LICENSES/CC-BY-SA-4.0.txt
%{_userunitdir}/graphical-session.target.wants/
%{_bindir}/shapebit-extensions
%{_userunitdir}/shapebit-shell.service
%{_userunitdir}/shapebit-shell-safe.service
%{_datadir}/shapebit/
%{_datadir}/applications/software.shapebit.Settings.desktop
%{_datadir}/icons/hicolor/scalable/apps/software.shapebit.Settings.svg
