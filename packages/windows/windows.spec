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
# The compositor and the session. Hyprland, its dialogs, hypridle,
# xdg-desktop-portal-hyprland, and Quickshell come from a third-party COPR
# (repositories/system/hyprland.repo); Fedora has no Hyprland.
Requires:       hyprland
Requires:       uwsm
# Hyprland's own dialogs, such as when an application stops responding; it
# warns on the screen without them.
Requires:       hyprland-guiutils

%description
Hyprland, configured as ShapeBit's: its layouts, workspaces, and keyboard
shortcuts, the session that starts it, and applications without window
buttons of their own.

%prep
%autosetup -n windows

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_userunitdir}/wayland-wm@.service.d/
%{_datadir}/desktop/
%{_datadir}/glib-2.0/schemas/window-buttons.gschema.override
%{_datadir}/wayland-sessions/desktop.desktop
