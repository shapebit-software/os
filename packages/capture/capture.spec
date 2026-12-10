# Capture: screenshots, screen and voice recordings, and the camera.
Name:           shapebit-capture
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Capture: screenshots, screen and voice recordings, and the camera
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        capture.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Its user interface, in the shell (overlay, shell-extension/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Requires:       shapebit-portal-shell = %{version}-%{release}
Provides:       shell-extension(capture)
# Screenshots and recordings (shell-extension/Capture.qml), to the person's
# Pictures and Videos.
Requires:       grim
Requires:       slurp
Requires:       wf-recorder
Requires:       xdg-user-dirs
# Voice and camera recordings (camera) and Skip silence (skip-silence), on the
# ffmpeg libraries that wf-recorder already brings; Opus and VP9, as no H.264 is
# shipped.
Requires:       ffmpeg-free
# Skip silence measures how loud the recording is with NumPy.
Requires:       python3-numpy

%description
Screenshots and recordings of the screen, the voice, and the camera, with
Skip silence, through its capture overlay in the shell, which also picks
what to share.

%prep
%autosetup -n capture

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_libexecdir}/shapebit/
%{_datadir}/shapebit/
