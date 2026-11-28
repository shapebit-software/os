# Capture: screenshots, screen and voice recordings, and the camera.
Name:           shapebit-capture
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Capture: screenshots, screen and voice recordings, and the camera
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        capture.tar.gz
BuildArch:      noarch
BuildRequires:  make
# Its user interface, in the shell (src/shell, feature.qml).
Requires:       shapebit-shell = %{version}-%{release}
# Screenshots and recordings (src/shell/Capture.qml), to the person's
# Pictures and Videos.
Requires:       grim
Requires:       slurp
Requires:       wf-recorder
Requires:       xdg-user-dirs
# Voice and camera recordings (camera) and Skip silence (skip-silence), on the
# ffmpeg libraries that wf-recorder already brings; Opus and VP9, as no H.264 is
# shipped.
Requires:       ffmpeg-free

%description
Screenshots and recordings of the screen, the voice, and the camera, with
Skip silence, through its capture overlay in the shell, which also picks
what to share.

%prep
%autosetup -n capture

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
%{_libexecdir}/desktop/
%{_datadir}/desktop/
