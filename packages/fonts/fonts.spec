# Fonts: the system's font chains, IBM Plex, then Noto, then emoji.
Name:           shapebit-fonts
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Fonts: IBM Plex, then Noto, then emoji, for every role and script
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        fonts.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The fonts, each under the SIL Open Font License, from Fedora, but for
# IBM Plex Sans SC, JP, and KR, which ShapeBit builds (ibm-plex-sans-*-fonts/).
Requires:       ibm-plex-sans-fonts
Requires:       ibm-plex-serif-fonts
Requires:       ibm-plex-mono-fonts
Requires:       ibm-plex-sans-arabic-fonts
Requires:       ibm-plex-sans-sc-fonts
Requires:       ibm-plex-sans-jp-fonts
Requires:       ibm-plex-sans-kr-fonts
Requires:       google-noto-naskh-arabic-vf-fonts
Requires:       google-noto-serif-cjk-vf-fonts
Requires:       google-noto-sans-mono-cjk-vf-fonts
Requires:       google-noto-sans-vf-fonts
Requires:       google-noto-serif-vf-fonts
Requires:       google-noto-sans-mono-vf-fonts
Requires:       google-noto-color-emoji-fonts
Requires:       fontconfig

%description
The system's fonts and the fontconfig rules that order them, one chain a
role: IBM Plex wherever it has a font for the role and the script (Latin,
Cyrillic, Greek, Arabic, Simplified Chinese, Japanese, Korean), Noto where
it has none, then Noto Color Emoji, and GTK's fonts naming those roles. A
person's own choice comes first.

%package shell
Summary:        Fonts in Settings: a font for each role, and one's own
License:        GPL-3.0-or-later AND MIT
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Requires:       fontconfig
Provides:       shell-extension(fonts)

%description shell
In Settings > Appearance, a font for each role, Interface, Sans-serif,
Serif, and Monospace, from every font installed, and adding a font file of
one's own: the shell extension qs.fonts.

%prep
%autosetup -n fonts

%install
%make_install

%files
%license LICENSES/MIT.txt
%{_datadir}/fontconfig/conf.avail/52-desktop-fonts.conf
%{_sysconfdir}/fonts/conf.d/52-desktop-fonts.conf
%{_datadir}/glib-2.0/schemas/desktop-fonts.gschema.override

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/shell/fonts/
%{_datadir}/shapebit/shell/extensions/fonts.qml
%{_datadir}/shapebit/translations/*/fonts.qm
