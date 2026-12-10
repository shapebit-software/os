# Licenses: Settings > About > Licenses, and the license notices
# that some installed Fedora packages lack, taken from their exact source RPMs
# by notices/collect.py into /usr/share/licenses/<package>/.
# Built last in the image build (images/desktop/Containerfile), where the
# packages the notices are for are installed, with
#   --define "cache CACHE" --define "notices_licenses $(notices/collect.py --licenses)"
# where CACHE keeps the downloaded source RPMs between builds, and
# notices_licenses names the licenses of the notices that the collector's rules
# are for.

Name:           shapebit-licenses
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Licenses: Settings > About > Licenses, and the notices some packages lack
# ShapeBit's, for the reader; each notice is under the terms of
# the package whose folder holds it: the licenses of the installed packages
# that the collector's rules are for.
License:        GPL-3.0-or-later AND %{notices_licenses}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        licenses.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its helper's words in the person's language come from desktop_translations
# where shapebit-language is, as on the desktop; the medium, without it, has
# them in English.

%description
The reader of every component's license texts that
Settings > About > Licenses shows; and the license notices that some installed Fedora
packages lack, from their exact source RPMs. It shares each folder in
/usr/share/licenses with the package the notices are for.

%package shell
Summary:        Settings > About > Licenses, the shell extension qs.licenses
License:        GPL-3.0-or-later
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(licenses)
Requires:       shapebit-account = %{version}-%{release}
# Its rows and page are in Settings > About.
Requires:       shapebit-about = %{version}-%{release}

%description shell
Settings > About > Licenses, which reads every component's license texts: apart, so
that the installer's medium keeps the texts without the shell.

%prep
%autosetup -n licenses

%install
%make_install
# Of the texts its tarball carries, those of ShapeBit's own licenses that
# License names, the notices' included; the notices bring their own.
mkdir own
for id in GPL-3.0-or-later LGPL-3.0-or-later MIT CC-BY-SA-4.0 LicenseRef-Brand; do
  if [ -f LICENSES/$id.txt ]; then cp LICENSES/$id.txt own/; fi
done
# The notices, the committed ones that the Makefile installs (notices)
# and the collected ones, are license files, listed as they are found; the
# folders are shared with their packages.
python3 notices/collect.py %{buildroot} %{cache}
(cd %{buildroot}%{_datadir}/licenses
 find . -mindepth 1 -maxdepth 1 -type d ! -name shapebit | sed 's|^\.|%%dir %{_datadir}/licenses|'
 find . -mindepth 2 -type d ! -path './shapebit*' | sed 's|^\.|%%dir %{_datadir}/licenses|'
 find . -type f ! -path './shapebit/*' | sed 's|^\.|%%license %{_datadir}/licenses|') >notices.files

%files -f notices.files
%license own/*
%{_libexecdir}/shapebit/licenses
%{_datadir}/shapebit/locale/*/LC_MESSAGES/licenses.mo

%files shell
%license own/GPL-3.0-or-later.txt
%{_datadir}/shapebit/shell/licenses/
%{_datadir}/shapebit/shell/extensions/licenses.qml
%{_datadir}/shapebit/translations/*/licenses.qm
