# The assistant: answers and actions, on the computer or online.
# Its service is built with Fedora's cargo macros, offline, with Fedora's
# crates.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the service is built from, which Fedora's cargo
# license summary prints in the build; tools/dev's test_cargo.py checks that
# this is them.
%global crates_license (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND Apache-2.0 AND LGPL-3.0-or-later AND MIT AND Unicode-3.0 AND Zlib

Name:           shapebit-assistant
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        The assistant: answers and actions, on the computer or online
License:        GPL-3.0-or-later AND MIT AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        assistant.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-html-escape+default-devel
BuildRequires:  rust-libc+default-devel
BuildRequires:  rust-ureq-devel
BuildRequires:  rust-ureq+native-tls-no-default-devel
# ShapeBit's own crate, which the image build installs first (packages/plumbing).
BuildRequires:  shapebit-plumbing
BuildRequires:  rust-serde_json+default-devel
BuildRequires:  rust-serde_json+preserve_order-devel
# And those of its feature online, which its tests build with (make test,
# test_assistant_online.py), and the package without.
BuildRequires:  rust-jsonwebtoken-devel
BuildRequires:  rust-ring+default-devel
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The assistant's language model server (shapebit-llama-server@.service), built from
# llama.cpp (third-party/llama-server/, published in ShapeBit's repository); Fedora's
# llama-cpp is too old for Gemma 4. The model it serves is downloaded (extras).
Requires:       llama-server
# Its models are extras; it hears through speech (hear).
Requires:       shapebit-extras = %{version}-%{release}
Requires:       shapebit-speech = %{version}-%{release}
# Its words in the person's language, as Settings chose it (shapebit-language's
# language.conf and catalogs' folder).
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
# (shell-extension/Assistant.qml). Other packages bring it now; it is named so it stays.
Requires:       sound-theme-freedesktop

%description shell
The assistant's panel, bubbles, button, and Settings > Assistant, and
Super, which opens it, the shell extension qs.assistant.

%prep
%autosetup -n assistant
%cargo_prep

%build
%cargo_build
%{cargo_license_summary}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM. Not
# %%cargo_vendor_manifest's, which lists the crates of every feature, as
# cargo vendor would: those of the feature online too, which the package is
# built without.
%{__cargo} tree --offline --edges normal,build --prefix none --format '{p}' |
  sed -n 's/^\([^ ]*\) \(v[^ ]*\).*/\1 \2/p' | grep -v '^assistant ' | sort -u >cargo-vendor.txt

%install
%make_install PROGRAMS=target/rpm
# Each crate's license texts, which their licenses require to ship with the
# program, from Fedora's registry, in crates/, which %files lists as license
# texts: rpm puts them, with the crates' list, in the package's own folder.
licenses=crates
while read -r name version; do
  crate=$name-${version#v}
  texts=$(find %{cargo_registry}/$crate -maxdepth 1 -type f \( -iname 'licen[cs]e*' -o -iname 'unlicen[cs]e*' \
    -o -iname 'copying*' -o -iname 'notice*' \))
  if [ -z "$texts" ]; then echo "error: the crate $crate has no license text" >&2; exit 1; fi
  install -Dm644 -t $licenses/$crate $texts
done <cargo-vendor.txt
%find_lang %{name}

%files -f %{name}.lang
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/LGPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license cargo-vendor.txt
%license crates/*
%{_userunitdir}/shapebit-assistant.service
%{_userunitdir}/shapebit-assistant.socket
%{_userunitdir}/shapebit-language-model-ready@.service
%{_userunitdir}/shapebit-language-model@.service
%{_userunitdir}/shapebit-language-model@.socket
%{_userunitdir}/shapebit-llama-server@.service
%{_userunitdir}/sockets.target.wants/shapebit-assistant.socket
%{_libexecdir}/shapebit/assistant
%{_datadir}/shapebit/assistant/

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/compositor/shortcuts.d/assistant.lua
%{_datadir}/shapebit/shell/assistant/
%{_datadir}/shapebit/shell/extensions/assistant.qml
%{_datadir}/shapebit/translations/*/assistant.qm
