# The shell: bars, dock, panels, Settings, notifications, and the lock screen.
Name:           shapebit-shell
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The shell: bars, dock, panels, Settings, notifications, and the lock screen
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        shell.tar.gz
BuildArch:      noarch
BuildRequires:  make
# The shell, and its colors (the QML module Colors).
Requires:       quickshell
Requires:       shapebit-colors = %{version}-%{release}
# The programs it runs: the one queue of downloads, which it keeps; the
# microphone's level (sound); and, until their user interfaces are features of
# their own, the extras' helper and the connection agent.
Requires:       shapebit-downloads = %{version}-%{release}
Requires:       shapebit-sound = %{version}-%{release}
Requires:       shapebit-extras = %{version}-%{release}
Requires:       shapebit-network = %{version}-%{release}
# Idle time, the lock screen, and sleep (services/Idle.qml).
Requires:       hypridle
# The clipboard, kept after the application it came from closes (services/Clipboard.qml).
Requires:       clipman
Requires:       wl-clipboard
# The display's brightness and the power profile.
Requires:       brightnessctl
Requires:       power-profiles-daemon
# Battery state (services/Battery.qml).
Requires:       upower
# The shell's monospace font.
Requires:       jetbrains-mono-fonts

%description
The Quickshell shell: the system bar and the dock with their panels,
Settings, notifications, the window switcher, the capture overlay, and the
lock screen. See README.md.

%prep
%autosetup -n shell

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/graphical-session.target.wants/
%{_userunitdir}/shell.service
%{_datadir}/desktop/
