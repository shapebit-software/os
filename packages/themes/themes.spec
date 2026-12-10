# Themes: the desktop's palette and themes, and the QML module that reads them.
# A standard spec: Source0 is this folder as a tarball, with the texts of the
# licenses that License names in LICENSES/ (images' rpmbuild.sh makes it in
# the image build). Without image_version, its version is 0.

Name:           shapebit-themes
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Themes: the desktop's palette and themes, and the QML module that reads them
License:        LGPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        themes.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist

%description
The desktop's palette (palette.toml) and its built-in themes, ShapeBit
Light, Dark, and Night, each as written and resolved, and Themes, the QML
module that reads them, which the shell, the lock screen, the login screen,
and the installer use.

%package shell
Summary:        The themes in the shell: their choice in Settings > Appearance, and one's own
Requires:       %{name} = %{version}-%{release}
# Its helpers' words in the person's language (desktop_translations).
Requires:       shapebit-language = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
# Adding the person's own themes (importing/theme-import): the schema's checks.
Requires:       python3
Requires:       python3-jsonschema
Provides:       shell-extension(themes)

%description shell
The themes of the light and the dark appearance in Settings > Appearance, the
Themes page to choose them, see them for a moment, and add one's own, and
theme-import, which checks and keeps those: the shell extension qs.themes,
apart, so that the login screen and the installer's medium have the themes
without the shell.

%prep
%autosetup -n themes

%install
%make_install

%files
%license LICENSES/LGPL-3.0-or-later.txt
%{_datadir}/shapebit/themes/
%{_prefix}/lib64/qt6/qml/Themes/
%{_prefix}/lib/environment.d/60-themes.conf

%files shell
%license LICENSES/LGPL-3.0-or-later.txt
%{_datadir}/shapebit/shell/themes/
%{_datadir}/shapebit/shell/extensions/themes.qml
%{_datadir}/shapebit/locale/*/LC_MESSAGES/themes.mo
%{_datadir}/shapebit/translations/*/themes.qm
%{_libexecdir}/shapebit/theme-import
%{_libexecdir}/shapebit/themes/
