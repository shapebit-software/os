# Portal: what applications ask of the desktop.
Name:           shapebit-portal
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Portal: what applications ask of the desktop, sharing the screen too
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        portal.tar.gz
BuildArch:      noarch
BuildRequires:  make
# The portal backend and the share picker run on GObject.
Requires:       python3-gobject
# Hyprland's portal, which portals.conf picks for global shortcuts and screen
# sharing; it asks the share picker what to share (xdph.conf).
Requires:       xdg-desktop-portal-hyprland

%description
The shell's portal backend, which xdg-desktop-portal asks for everything an
application needs from the desktop but global shortcuts and secrets: opening
and saving files, settings, questions, and sharing the screen, where
Hyprland's portal shares it and the share picker asks the person, in the
shell's capture overlay, what to share.

%prep
%autosetup -n portal

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_prefix}/lib/environment.d/60-portals.conf
%{_userunitdir}/xdg-desktop-portal-hyprland.service.d/
%{_libexecdir}/desktop/
%{_datadir}/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service
%{_datadir}/desktop/
%{_datadir}/xdg-desktop-portal/portals/shell.portal
%{_datadir}/xdg-desktop-portal/shapebit-portals.conf
