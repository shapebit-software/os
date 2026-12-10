# Devices: battery, brightness, displays, and mice and touchpads.
Name:           shapebit-devices
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Devices: battery, brightness, displays, and mice and touchpads
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        devices.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(devices)
# The display's brightness (shell-extension/brightness/Brightness.qml) and the power profile (shell-extension/battery/BatteryPanel.qml).
Requires:       brightnessctl
# External displays' brightness, through DDC/CI, with its udev rule that
# gives the person signed in their I2C buses (shell-extension/brightness/Brightness.qml).
Requires:       ddcutil
Requires:       power-profiles-daemon
# Battery state (shell-extension/battery/Battery.qml).
Requires:       upower
# Mice and touchpads that come and go (shell-extension/pointer/Pointer.qml).
Requires:       systemd-udev
# busctl (shell-extension/battery/Battery.qml), systemd-inhibit (shell-extension/PowerButton.qml).
Requires:       systemd

%description
The battery and the display's brightness on the shell's bars, where the
computer has them, with the power profile; and Settings > Display and
Mouse: the displays' arrangement, modes, scales, mirrors, and the
primary display, and the mice and touchpads.

%prep
%autosetup -n devices

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/
