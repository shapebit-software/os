# Language: input language, keyboard layouts, and the system's language.
Name:           shapebit-language
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Language: input language, keyboard layouts, and the system's language
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        language.tar.gz
BuildArch:      noarch
BuildRequires:  make
# Its user interface, in the shell (extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(language)

%description
The input language on the shell's bars, the keyboard layouts to switch
between, Settings > Keyboard, and Settings > Language & Region, which
also sets the system's language.

%prep
%autosetup -n language

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/desktop/
