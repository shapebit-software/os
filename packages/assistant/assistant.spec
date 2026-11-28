# The assistant: answers and actions, on the computer or online.
Name:           shapebit-assistant
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The assistant: answers and actions, on the computer or online
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        assistant.tar.gz
BuildArch:      noarch
BuildRequires:  make
# The assistant's language model server (llama-server@.service), built from
# llama.cpp (llama-server/ here, published in ShapeBit's repository); Fedora's
# llama-cpp is too old for Gemma 4. The model it serves is downloaded (extras).
Requires:       llama-server
# Its panel, bubbles, button, and Settings > Assistant are in the shell
# (src/shell, src/feature.qml), which shows them.
Requires:       shapebit-shell = %{version}-%{release}
# The assistant's soft sound when it takes a spoken request (the shell's
# services/Assistant.qml). Other packages bring it now; it is named so it stays.
Requires:       sound-theme-freedesktop

%description
The assistant answers and acts through typed actions, with a language model
on the computer (llama-server) or an online one; its model is an extra.

%prep
%autosetup -n assistant

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_userunitdir}/assistant.service
%{_userunitdir}/assistant.socket
%{_userunitdir}/language-model-ready@.service
%{_userunitdir}/language-model@.service
%{_userunitdir}/language-model@.socket
%{_userunitdir}/llama-server@.service
%{_userunitdir}/sockets.target.wants/assistant.socket
%{_libexecdir}/desktop/
%{_datadir}/desktop/
