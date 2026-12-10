# Speech: what is said, written down, for dictation, the assistant, and captions.
# hear and speech-engine are built with Fedora's cargo macros, offline, with
# Fedora's crates; speech-engine runs the models through sherpa-onnx's and
# ONNX Runtime's C APIs, whose bindings bindgen makes in the build.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the programs are built from, which Fedora's cargo license
# summary prints in the build; tools/dev's test_cargo.py checks that this is
# them.
%global crates_license (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND LGPL-3.0-or-later AND MIT

Name:           shapebit-speech
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Speech: what is said, written down, on the computer
License:        GPL-3.0-or-later AND MIT AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        speech.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-libc+default-devel
# ShapeBit's own crate, which the image build installs first (packages/plumbing).
BuildRequires:  shapebit-plumbing
BuildRequires:  rust-rustfft-devel
BuildRequires:  rust-serde_json+default-devel
BuildRequires:  rust-bindgen+runtime-devel
# The C APIs speech-engine is built against, and the libclang bindgen reads them with.
BuildRequires:  clang-devel
BuildRequires:  onnxruntime-devel
BuildRequires:  sherpa-onnx-devel
# pw-record hears the microphone, and pw-play sounds its cues.
Requires:       pipewire-utils
# sherpa-onnx, which writes speech down, is not Fedora's: ShapeBit builds it
# against Fedora's ONNX Runtime (third-party/sherpa-onnx/), which speech-engine also runs
# Smart Turn on, to hear when the person is done speaking in voice mode.
Requires:       sherpa-onnx
# Parakeet, which writes speech down, is an extra.
Requires:       shapebit-extras = %{version}-%{release}

%description
Speech writes down what is said, with Parakeet on the computer through
sherpa-onnx (third-party/sherpa-onnx/ here, published in ShapeBit's
repository): hear, for dictation and the assistant's voice, and
shapebit-speech-model.service, which keeps the model loaded for them and for captions.

%prep
%autosetup -n speech
%cargo_prep

%build
%cargo_build -f sherpa
%{cargo_license_summary -f sherpa}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM. Only those
# in the programs: %%cargo_vendor_manifest would name bindgen's too, which
# only the build runs.
%{__cargo} tree --offline --edges normal --features sherpa --prefix none --format '{p}' \
  | sed -n 's/^\([^ ]*\) \(v[^ ]*\).*/\1 \2/p' | grep -v '^speech ' | sort -u >cargo-vendor.txt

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
%{_userunitdir}/sockets.target.wants/shapebit-speech-model.socket
%{_userunitdir}/shapebit-speech-model.service
%{_userunitdir}/shapebit-speech-model.socket
%{_libexecdir}/shapebit/
