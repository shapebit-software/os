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
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The portal backend and the share picker run on GObject.
Requires:       python3-gobject
# Hyprland's portal, which portals.conf picks for global shortcuts and screen
# sharing; it asks the share picker what to share (xdph.conf).
Requires:       xdg-desktop-portal-hyprland
# Its helpers' words in the person's language (desktop_translations).
Requires:       shapebit-language = %{version}-%{release}

%description
The shell's portal backend, which xdg-desktop-portal asks for everything an
application needs from the desktop but global shortcuts and secrets: opening
and saving files, settings, questions, and sharing the screen, where
Hyprland's portal shares it and the share picker asks the person, in the
shell's capture overlay, what to share.

%package shell
Summary:        The portal in the shell: the file chooser and the questions
License:        GPL-3.0-or-later
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(portal)
# The person's details (qs.account) and the wallpaper that applications set (qs.wallpaper).
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-wallpaper-shell = %{version}-%{release}

%description shell
The shell's end of the portal backend: the file chooser and the
questions that applications ask, the shell extension qs.portal.

%prep
%autosetup -n portal

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_prefix}/lib/environment.d/60-portals.conf
%{_userunitdir}/xdg-desktop-portal-hyprland.service.d/
%{_libexecdir}/desktop/
%{_datadir}/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service
%{_datadir}/desktop/portal/
%{_datadir}/xdg-desktop-portal/portals/shell.portal
%{_datadir}/xdg-desktop-portal/shapebit-portals.conf
%{_datadir}/desktop/locale/*/LC_MESSAGES/portal.mo

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/desktop/shell/portal/
%{_datadir}/desktop/shell/extensions/portal.qml
%{_datadir}/desktop/translations/*/portal.qm
