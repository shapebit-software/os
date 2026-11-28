# Network: joining Wi-Fi networks and VPNs from the shell.
# A standard spec: Source0 is this folder as a tarball (images' rpmbuild.sh);
# the connection agent is built with Fedora's cargo macros, offline, with
# Fedora's crates.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the connection agent is built from, which
# Fedora's cargo license summary prints in the build; network's test_crates.py checks
# that this is them.
%global crates_license (Apache-2.0 OR Apache-2.0 WITH LLVM-exception OR MIT) AND (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND MIT AND Unicode-3.0

Name:           shapebit-network
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Network: joining Wi-Fi networks and VPNs from the shell
License:        GPL-3.0-or-later AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        network.tar.gz
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-async-channel+default-devel
BuildRequires:  rust-async-executor+default-devel
BuildRequires:  rust-async-io+default-devel
BuildRequires:  rust-futures-lite+default-devel
BuildRequires:  rust-serde+default-devel
BuildRequires:  rust-serde_json+default-devel
BuildRequires:  rust-zbus-devel
BuildRequires:  rust-zbus+default-rt-devel
BuildRequires:  rust-zbus+proxy-devel
BuildRequires:  rust-zbus+service-devel

%description
The connection agent, which the shell's network panel talks to: it joins
Wi-Fi networks with the password the person types, through NetworkManager,
and pairs Bluetooth devices, through BlueZ.

%prep
%autosetup -n network
%cargo_prep

%build
%cargo_build
%{cargo_license_summary}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM.
%cargo_vendor_manifest

%install
install -Dm755 target/rpm/connection-agent %{buildroot}%{_libexecdir}/desktop/connection-agent
# The crates' list, and each crate's license texts, which their licenses
# require to ship with the program, from Fedora's registry.
licenses=%{buildroot}%{_datadir}/licenses/shapebit-network
install -Dm644 -t $licenses cargo-vendor.txt
while read -r name version; do
  crate=$name-${version#v}
  texts=$(find %{cargo_registry}/$crate -maxdepth 1 -type f \( -iname 'licen[cs]e*' -o -iname 'unlicen[cs]e*' \
    -o -iname 'copying*' -o -iname 'notice*' \))
  if [ -z "$texts" ]; then echo "error: the crate $crate has no license text" >&2; exit 1; fi
  install -Dm644 -t $licenses/$crate $texts
done <cargo-vendor.txt
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_libexecdir}/desktop/
%{_datadir}/licenses/shapebit-network/
