# Sound: PipeWire, and the microphone's level for the shell, which is built
# with Fedora's cargo macros, offline, from the standard library alone.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}

Name:           shapebit-sound
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Sound: PipeWire, and the microphone's level for the shell
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        sound.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# Sound (shell-extension/Audio.qml), for applications through PulseAudio and ALSA too.
Requires:       pipewire
Requires:       wireplumber
Requires:       pipewire-pulseaudio
Requires:       pipewire-alsa
Requires:       rtkit
# pw-record (microphone-level), and pw-dump and pw-cli, which read and set
# the devices' profiles (shell-extension/Audio.qml).
Requires:       pipewire-utils

%description
Sound for applications through PipeWire, PulseAudio, and ALSA, and the
microphone's level while an application records, which the shell shows.

%package shell
Summary:        Sound in the shell: the microphone and sound on the bars, and their keys
License:        GPL-3.0-or-later
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(sound)

%description shell
The microphone and the sound on the shell's bars, with their panels,
Settings > Sound, and the sound and media keys, the shell extension
qs.sound.

%prep
%autosetup -n sound
%cargo_prep

%build
%cargo_build

%install
%make_install PROGRAMS=target/rpm

%files
%license LICENSES/GPL-3.0-or-later.txt
%{_libexecdir}/shapebit/

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/shapebit/shell/sound/
%{_datadir}/shapebit/shell/extensions/sound.qml
%{_datadir}/shapebit/translations/*/sound.qm
