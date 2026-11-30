# Sound: PipeWire, and the bar's microphone level.
Name:           shapebit-sound
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Sound: PipeWire, and the bar's microphone level
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        sound.tar.gz
BuildArch:      noarch
BuildRequires:  make
# Sound (the shell's services/devices/Audio.qml), for applications through PulseAudio and ALSA too.
Requires:       pipewire
Requires:       wireplumber
Requires:       pipewire-pulseaudio
Requires:       pipewire-alsa
Requires:       rtkit

%description
Sound for applications through PipeWire, PulseAudio, and ALSA, and the
microphone's level for the bar's microphone.

%prep
%autosetup -n sound

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%{_libexecdir}/desktop/
