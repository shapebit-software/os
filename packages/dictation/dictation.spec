# Dictation: speech written into the application in use.
Name:           shapebit-dictation
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Dictation: speech written into the application in use
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        dictation.tar.gz
BuildArch:      noarch
BuildRequires:  make
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# pw-record hears the microphone. The text goes in as the input method, which
# needs no package; wtype types it only when the person asks, for applications
# that do not say if they have a text field.
Requires:       pipewire-utils
Requires:       wtype
# sherpa-onnx, which writes speech down, is not Fedora's: ShapeBit builds it
# against Fedora's ONNX Runtime (sherpa-onnx/), and Parakeet, which it runs, is
# downloaded (extras). dictate-engine uses Fedora's NumPy.
Requires:       python3-sherpa-onnx
Requires:       python3-numpy
# ONNX Runtime for Smart Turn, which hears when the person is done speaking in
# voice mode (dictate-engine); sherpa-onnx links the same library but has no
# Python interface to it.
Requires:       python3-onnxruntime
# Parakeet, which writes speech down, is an extra.
Requires:       shapebit-extras = %{version}-%{release}

%description
Dictation writes speech into the application in use, with Parakeet on the
computer through sherpa-onnx (sherpa-onnx/ here, published in ShapeBit's
repository).

%package shell
Summary:        Dictation in the shell: its button, pills, keys, and settings
License:        GPL-3.0-or-later AND MIT
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(dictation)
# The lock (qs.lock) and the microphone (qs.sound).
Requires:       shapebit-lock = %{version}-%{release}
Requires:       shapebit-sound-shell = %{version}-%{release}

%description shell
Dictation's button, its pills, its keys, and its settings, the shell
extension qs.dictation.

%prep
%autosetup -n dictation

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/sockets.target.wants/speech-model.socket
%{_userunitdir}/speech-model.service
%{_userunitdir}/speech-model.socket
%{_libexecdir}/desktop/

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/desktop/compositor/shortcuts.d/dictation.lua
%{_datadir}/desktop/shell/dictation/
%{_datadir}/desktop/shell/extensions/dictation.qml
%{_datadir}/desktop/translations/*/dictation.qm
