# The shell: the frame that extensions add to, with its bars and Settings.
Name:           shapebit-shell
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The shell: the frame that extensions add to, with its bars and Settings
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        shell.tar.gz
BuildArch:      noarch
BuildRequires:  make
# The shell, and its colors (the QML module Colors).
Requires:       quickshell
Requires:       shapebit-colors = %{version}-%{release}
# The shell's monospace font.
Requires:       jetbrains-mono-fonts

%description
The Quickshell shell, the frame that extensions add to: the bars with
their items and panels, the hot corner, Settings, the list of keyboard
shortcuts, and the settings' store. See README.md.

%prep
%autosetup -n shell

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/graphical-session.target.wants/
%{_bindir}/desktop-extensions
%{_userunitdir}/shell.service
%{_userunitdir}/shell-safe.service
%{_datadir}/desktop/
