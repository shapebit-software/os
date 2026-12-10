# Language: the shell in the person's language, and its settings. A standard
# spec: Source0 is this folder as a tarball, with the texts of the licenses
# that License names in LICENSES/ (images' rpmbuild.sh makes it in the image
# build). Without image_version, its version is 0.

%global debug_package %{nil}

Name:           shapebit-language
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Language: the QML module ShapeBit.Translations, the helpers' module, and the catalogs
License:        LGPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        language.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
# The packages' catalogs, compiled from their .po files, and its test's.
BuildRequires:  qt6-linguist
BuildRequires:  gettext
# %%{python3_sitelib}, where the helpers' module goes.
BuildRequires:  python3-rpm-macros
Requires:       qt6-qtdeclarative
# Qt's own words, such as those of its text fields' menus.
Requires:       qt6-qttranslations

%description
Translations, the QML module that loads every package's catalog for the
person's language, over the packages' English catalogs of plural forms, into
the shell, and switches it at once; shapebit.translations, the Python module
with which the desktop's helpers read theirs; and the folders those catalogs
are in, one folder a language.

%package shell
Summary:        Language in the shell: input language, keyboards, and Language & Region
License:        GPL-3.0-or-later AND MIT
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
# The input methods among the keyboards, which it tells Fcitx5 about (busctl).
Requires:       shapebit-input-methods = %{version}-%{release}
# localectl changes the system's language; glibc's locale lists those installed.
Requires:       systemd
Requires:       glibc-common
Provides:       shell-extension(language)

%description shell
The input language on the shell's bars, the keyboard layouts to switch
between, Settings > Keyboard, and Settings > Language & Region, with each
person's language and formats and the system's language: the shell
extension qs.language.

%prep
%autosetup -n language

%build
%make_build build

%install
%make_install

%files
%license LICENSES/LGPL-3.0-or-later.txt
%{_prefix}/lib64/qt6/qml/ShapeBit/Translations/
%dir %{_datadir}/shapebit/translations/
%dir %{python3_sitelib}/shapebit/
%pycached %{python3_sitelib}/shapebit/translations.py

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/shell/language/
%{_datadir}/shapebit/shell/extensions/language.qml
%{_datadir}/shapebit/translations/*/language.qm
