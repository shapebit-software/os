# Licenses: Settings > Licenses, and the license notices
# that some installed Fedora packages lack, taken from their exact source RPMs
# by notices.py into /usr/share/licenses/<package>/.
# Built last in the image build (images/desktop/Containerfile), where the
# packages the notices are for are installed, with
#   --define "cache CACHE" --define "notices_licenses $(tools/notices.py --licenses)"
# where CACHE keeps the downloaded source RPMs between builds, and
# notices_licenses names the licenses of the notices that notices.py's rules
# are for.

Name:           shapebit-licenses
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Licenses: Settings > Licenses, and the notices some packages lack
# ShapeBit's, for the reader; each notice is under the terms of
# the package whose folder holds it: the licenses of the installed packages
# that notices.py's rules are for.
License:        GPL-3.0-or-later AND %{notices_licenses}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        licenses.tar.gz
BuildArch:      noarch
BuildRequires:  make

%description
The reader of every component's license texts that
Settings > Licenses shows; and the license notices that some installed Fedora
packages lack, from their exact source RPMs. It shares each folder in
/usr/share/licenses with the package the notices are for.

%prep
%autosetup -n licenses

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once: here, each of ShapeBit's
# licenses that License names, the notices' included.
for id in GPL-3.0-or-later LGPL-3.0-or-later MIT CC-BY-SA-4.0 LicenseRef-Brand; do
  if [ -f LICENSES/$id.txt ]; then
    install -Dm644 LICENSES/$id.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-${id#LicenseRef-}.txt
  fi
done
# The notices, the committed ones that the Makefile installs (data/notices)
# and the collected ones, are license files, listed as they are found; the
# folders are shared with their packages.
python3 tools/notices.py %{buildroot} %{cache}
(cd %{buildroot}%{_datadir}/licenses
 find . -mindepth 1 -maxdepth 1 -type d ! -name shapebit | sed 's|^\.|%%dir %{_datadir}/licenses|'
 find . -mindepth 2 -type d ! -path './shapebit*' | sed 's|^\.|%%dir %{_datadir}/licenses|'
 find . -type f ! -path './shapebit/*' | sed 's|^\.|%%license %{_datadir}/licenses|') >notices

%files -f notices
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-*.txt
%{_libexecdir}/desktop/licenses
