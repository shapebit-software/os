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
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (app-center, shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(apps)
Requires:       shapebit-notifications = %{version}-%{release}
Requires:       shapebit-welcome = %{version}-%{release}
Requires:       shapebit-windows-shell = %{version}-%{release}
# Installs and updates go through the one queue of downloads.
Requires:       shapebit-downloads = %{version}-%{release}
Requires:       shapebit-downloads-shell = %{version}-%{release}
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
# The apps' helpers (app, app-catalog) talk to Flatpak through GObject.
Requires:       python3-gobject
# Its helpers' words in the person's language (shapebit.translations).
Requires:       shapebit-language = %{version}-%{release}

%description
Applications come from Flatpak, with Flathub's remote, and Settings > Apps
installs, updates, and removes them in the person's own installation. Files
and Terminal are the built-in apps that are not Flatpaks; the desktop's
default apps, and Distrobox's image.

%prep
%autosetup -n apps

%install
%make_install FEDORA=%{fedora}
%find_lang %{name}

%files -f %{name}.lang
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/shapebit-app-update.service
%{_userunitdir}/shapebit-app-update.timer
%{_userunitdir}/timers.target.wants/
%{_libexecdir}/shapebit/
%{_datadir}/applications/shapebit-mimeapps.list
%{_datadir}/shapebit/
%{_datadir}/distrobox/
%{_datadir}/flatpak/remotes.d/flathub.flatpakrepo
