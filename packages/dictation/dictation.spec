# Dictation: speech written into the application in use.
# Its program is built with Fedora's cargo macros, offline, with Fedora's
# crates.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the program is built from, which Fedora's cargo
# license summary prints in the build; tools/dev's test_cargo.py checks that
# this is them.
%global crates_license (Apache-2.0 OR Apache-2.0 WITH LLVM-exception OR MIT) AND (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND LGPL-3.0-or-later AND MIT AND Unicode-3.0 AND Unicode-DFS-2016

Name:           shapebit-dictation
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Dictation: speech written into the application in use
License:        GPL-3.0-or-later AND MIT AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        dictation.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# ShapeBit's own crate, which the image build installs first
# (packages/plumbing), and its crates.
BuildRequires:  shapebit-plumbing
BuildRequires:  rust-libc+default-devel
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-regex+std-devel
BuildRequires:  rust-regex+unicode-case-devel
BuildRequires:  rust-regex+unicode-perl-devel
BuildRequires:  rust-serde_json+default-devel
BuildRequires:  rust-wayland-client+default-devel
BuildRequires:  rust-wayland-protocols-misc+client-devel
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# What is said, written down (hear). The text goes in as the input method,
# which needs no package; wtype types it only when the person asks, for
# applications that do not say if they have a text field.
Requires:       shapebit-speech = %{version}-%{release}
Requires:       wtype

%description
Dictation writes speech into the application in use, as speech writes it
down on the computer.

%package shell
Summary:        Dictation in the shell: its button, pills, keys, and settings
License:        GPL-3.0-or-later AND MIT
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(dictation)
# The lock (qs.lock), the microphone (qs.sound), and Parakeet's download (qs.extras).
Requires:       shapebit-lock = %{version}-%{release}
Requires:       shapebit-sound-shell = %{version}-%{release}
Requires:       shapebit-extras = %{version}-%{release}

%description shell
Dictation's button, its pills, its keys, and its settings, the shell
extension qs.dictation.

%prep
%autosetup -n dictation
%cargo_prep

%build
%cargo_build
%{cargo_license_summary}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM.
%cargo_vendor_manifest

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

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/LGPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%license cargo-vendor.txt
%license crates/*
%{_libexecdir}/shapebit/

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_datadir}/shapebit/compositor/shortcuts.d/dictation.lua
%{_datadir}/shapebit/shell/dictation/
%{_datadir}/shapebit/shell/extensions/dictation.qml
%{_datadir}/shapebit/translations/*/dictation.qm
