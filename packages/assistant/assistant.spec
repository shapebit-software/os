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
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The assistant's language model server (llama-server@.service), built from
# llama.cpp (llama-server/ here, published in ShapeBit's repository); Fedora's
# llama-cpp is too old for Gemma 4. The model it serves is downloaded (extras).
Requires:       llama-server
# Its models are extras; it hears through dictation (hear).
Requires:       shapebit-extras = %{version}-%{release}
Requires:       shapebit-dictation = %{version}-%{release}
# Its helpers' words in the person's language (desktop_translations).
Requires:       shapebit-language = %{version}-%{release}

%description
The assistant answers and acts through typed actions, with a language model
on the computer (llama-server) or an online one; its model is an extra.

%package shell
Summary:        The assistant in the shell: its panel, bubbles, button, and settings
License:        GPL-3.0-or-later AND MIT
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(assistant)
# What it shows and hears with: dictation (qs.dictation), the person
# (qs.account), dates (qs.clock), the input language (qs.language), the lock
# (qs.lock), notifications (qs.notifications), and the microphone (qs.sound).
Requires:       shapebit-dictation-shell = %{version}-%{release}
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-clock = %{version}-%{release}
Requires:       shapebit-language-shell = %{version}-%{release}
Requires:       shapebit-lock = %{version}-%{release}
Requires:       shapebit-notifications = %{version}-%{release}
Requires:       shapebit-sound-shell = %{version}-%{release}
# The assistant's soft sound when it takes a spoken request
# (conversation/Assistant.qml). Other packages bring it now; it is named so it stays.
Requires:       sound-theme-freedesktop

%description shell
The assistant's panel, bubbles, button, and Settings > Assistant, and
Super, which opens it, the shell extension qs.assistant.

%prep
%autosetup -n assistant

%install
%make_install

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_userunitdir}/assistant.service
%{_userunitdir}/assistant.socket
%{_userunitdir}/language-model-ready@.service
%{_userunitdir}/language-model@.service
%{_userunitdir}/language-model@.socket
%{_userunitdir}/llama-server@.service
%{_userunitdir}/sockets.target.wants/assistant.socket
%{_libexecdir}/desktop/
%{_datadir}/desktop/assistant/
%{_datadir}/desktop/locale/*/LC_MESSAGES/assistant.mo

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/desktop/compositor/shortcuts.d/assistant.lua
%{_datadir}/desktop/shell/assistant/
%{_datadir}/desktop/shell/extensions/assistant.qml
%{_datadir}/desktop/translations/*/assistant.qm
