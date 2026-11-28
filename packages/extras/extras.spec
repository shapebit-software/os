# Extras: what is too large for the OS image, such as speech and language models.
Name:           shapebit-extras
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Extras: what is too large for the OS image, such as speech and language models
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        extras.tar.gz
BuildArch:      noarch
BuildRequires:  make

%description
Downloads what is too large for the OS image and not everyone needs, such as
speech and language models, into /var/lib/extras; their license texts are
installed before they are downloaded.

%prep
%autosetup -n extras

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
%{_prefix}/lib/tmpfiles.d/extras.conf
%{_libexecdir}/desktop/
%{_datadir}/desktop/
%{_datadir}/licenses/gemma-4-e2b/
%{_datadir}/licenses/gemma-4-e2b-vision/
%{_datadir}/licenses/parakeet/
