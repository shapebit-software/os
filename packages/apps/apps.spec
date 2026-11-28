# Apps: Flathub, the built-in apps, and installing and updating apps.
Name:           shapebit-apps
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Apps: Flathub, the built-in apps, and installing and updating apps
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        apps.tar.gz
BuildArch:      noarch
BuildRequires:  make
# Its user interface, in the shell (src/shell, feature.qml).
Requires:       shapebit-shell = %{version}-%{release}
# Applications come from Flatpak, with Flathub's remote (flathub.flatpakrepo,
# as Flathub publishes it), which Flatpak adds by itself the first time it runs;
# its environment generators put the applications in the session's Apps.
# desktop-file-utils lets Flatpak record which applications open which types.
Requires:       flatpak
Requires:       desktop-file-utils
# Files (Nautilus) and Terminal (Ptyxis), the built-in apps that are not
# Flatpaks: GNOME publishes no Flatpak of Nautilus, and a terminal belongs
# outside a sandbox, on the system and its Distrobox containers, which Ptyxis
# opens too. They update and roll back with the OS. The other apps are
# recommended in Welcome and installed from Flathub. Where two apps open the
# same type, the desktop's default is in shapebit-mimeapps.list. Nautilus's
# thumbnailers draw the previews of images and videos.
Requires:       nautilus
Requires:       ptyxis
Requires:       glycin-thumbnailer
Requires:       gst-thumbnailers
# Distrobox, for development tools in containers (Podman is in the base
# image); this package sets its default image.
Requires:       distrobox
# The app installer (app-install, app-catalog) talks to Flatpak through GObject.
Requires:       python3-gobject

%description
Applications come from Flatpak, with Flathub's remote, and Settings > Apps
installs, updates, and removes them in the person's own installation. Files
and Terminal are the built-in apps that are not Flatpaks; the desktop's
default apps, and Distrobox's image.

%prep
%autosetup -n apps

%install
%make_install FEDORA=%{fedora}
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_userunitdir}/app-update.service
%{_userunitdir}/app-update.timer
%{_userunitdir}/timers.target.wants/
%{_libexecdir}/desktop/
%{_datadir}/applications/shapebit-mimeapps.list
%{_datadir}/desktop/
%{_datadir}/distrobox/
%{_datadir}/flatpak/remotes.d/flathub.flatpakrepo
