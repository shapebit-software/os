# The account: the system menu, picture, password, and admin prompt.
Name:           shapebit-account
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The account: the system menu, picture, password, and admin prompt
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        account.tar.gz
BuildArch:      noarch
BuildRequires:  make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(account)

%description
The system menu on the shell's bars, the way into Settings, with the
power actions; Settings > Account, with the person's picture and
password; and the session's polkit agent, which asks for an
administrator's password.

%prep
%autosetup -n account

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/desktop/
