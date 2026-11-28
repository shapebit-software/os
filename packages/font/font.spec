# Font: Instrument Sans, the system's font.
Name:           shapebit-font
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Font: Instrument Sans, the system's font
# Instrument Sans, under the SIL Open Font License; nothing of ShapeBit's own.
License:        OFL-1.1
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        font.tar.gz
BuildArch:      noarch
BuildRequires:  make

%description
Instrument Sans, the system's font, with its license.

%prep
%autosetup -n font

%install
%make_install

%files
%{_datadir}/fonts/instrument-sans/
%dir %{_datadir}/licenses/instrument-sans
%license %{_datadir}/licenses/instrument-sans/OFL.txt
