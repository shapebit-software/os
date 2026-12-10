# The wallpaper: the pictures and gradients, and each person's choice, which
# the shell, the login screen, and the installer show.
Name:           shapebit-wallpaper
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The wallpaper: its pictures and gradients, and each person's choice
License:        GPL-3.0-or-later AND MIT AND CC-BY-SA-4.0
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        wallpaper.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Checks the wallpapers, makes the pictures JPEGs, and measures them
# (pictures/build.py).
BuildRequires:  python3-pillow
BuildRequires:  python3-jsonschema
# The posters of videos, their first frames.
BuildRequires:  ffmpeg-free
# The marks it is measured against (the QML module ShapeBit.Themes).
Requires:       shapebit-themes = %{version}-%{release}

%description
The wallpapers to choose from, pictures and gradients, with Winter by
default; Wallpaper, the QML module that draws them; and the folder of each
person's choice, /var/lib/shapebit/wallpaper/USER, which the login screen
reads, made theirs at their sign-in.

%package shell
Summary:        The wallpaper in the shell: below every window, and its settings
License:        GPL-3.0-or-later AND MIT
Requires:       %{name} = %{version}-%{release}
# Its helpers' words in the person's language (shapebit.translations).
Requires:       shapebit-language = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
# Adding the person's own wallpapers (importing/wallpaper-import): their
# manifests' checks, previews, and measures.
Requires:       python3
Requires:       python3-jsonschema
Requires:       python3-pillow
# The clips of transitions and the videos of states (qml-library/ShapeBit/Wallpaper/Clip.qml,
# Loop.qml), WebM; and animations, WebP.
Requires:       qt6-qtmultimedia
Requires:       qt6-qtimageformats
Provides:       shell-extension(wallpaper)

%description shell
The wallpaper below every window, and its choice in Settings > Appearance, the
shell extension qs.wallpaper: apart, so that the login screen and the
installer's medium have the wallpapers without the shell.

%prep
%autosetup -n wallpaper

%install
%make_install
%find_lang %{name}

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license LICENSES/CC-BY-SA-4.0.txt
%{_datadir}/shapebit/backgrounds/
%{_prefix}/lib64/qt6/qml/ShapeBit/Wallpaper/
%{_libexecdir}/shapebit/wallpaper-folder
%{_prefix}/lib/systemd/system/user-runtime-dir@.service.d/wallpaper.conf
%{_prefix}/lib/tmpfiles.d/shapebit-wallpaper.conf

%files shell -f %{name}.lang
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/shell/wallpaper/
%{_datadir}/shapebit/shell/extensions/wallpaper.qml
%{_datadir}/shapebit/translations/*/wallpaper.qm
%{_libexecdir}/shapebit/wallpaper-import
%{_libexecdir}/shapebit/wallpaper/
