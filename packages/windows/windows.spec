# Windows: the compositor, its layouts, workspaces, and shortcuts.
Name:           shapebit-windows
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Windows: the compositor, its layouts, workspaces, and shortcuts
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        windows.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The compositor and the session. Hyprland, its dialogs, hypridle,
# xdg-desktop-portal-hyprland, and Quickshell come from a third-party COPR
# (repositories/hyprland.repo); Fedora has no Hyprland.
Requires:       hyprland
Requires:       uwsm
# Hyprland's own dialogs, such as when an application stops responding; it
# warns on the screen without them.
Requires:       hyprland-guiutils

%description
Hyprland, configured as ShapeBit's: its layouts, workspaces, and keyboard
shortcuts, the session that starts it, and applications without window
buttons of their own.

%package shell
Summary:        Windows in the shell: workspaces, tabs, the switcher, and their menus
License:        GPL-3.0-or-later AND MIT
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(windows)

%description shell
What the shell shows of the windows: the workspaces' maps, the tabs,
the handles that resize tiles, the window switcher, the window and
layout menus, and Settings > Windows, the shell extension qs.windows.

%prep
%autosetup -n windows

%install
%make_install

%files
%license LICENSES/MIT.txt
%{_userunitdir}/wayland-wm@.service.d/
%{_datadir}/shapebit/compositor/
%{_datadir}/glib-2.0/schemas/window-buttons.gschema.override
%{_datadir}/wayland-sessions/shapebit.desktop

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/shell/windows/
%{_datadir}/shapebit/shell/extensions/windows.qml
%{_datadir}/shapebit/translations/*/windows.qm
