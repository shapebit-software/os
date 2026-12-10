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
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Welcome's step and the control that offers one in Settings are the shell
# extension qs.extras.
Requires:       shapebit-shell = %{version}-%{release}
Requires:       shapebit-downloads-shell = %{version}-%{release}
Provides:       shell-extension(extras)
Requires:       shapebit-welcome = %{version}-%{release}
# Its helpers' words in the person's language (shapebit.translations).
Requires:       shapebit-language = %{version}-%{release}

%description
Downloads what is too large for the OS image and not everyone needs, such as
speech and language models, into /var/lib/shapebit/extras; their license
texts are installed before they are downloaded.

%prep
%autosetup -n extras

%install
%make_install
%find_lang %{name}

%files -f %{name}.lang
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_prefix}/lib/tmpfiles.d/shapebit-extras.conf
%{_libexecdir}/shapebit/
%{_datadir}/shapebit/
%{_datadir}/licenses/shapebit-extras/gemma-4-e2b/
%{_datadir}/licenses/shapebit-extras/gemma-4-e2b-vision/
%{_datadir}/licenses/shapebit-extras/parakeet/
