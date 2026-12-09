# Network: joining Wi-Fi networks and VPNs from the shell.
# A standard spec: Source0 is this folder as a tarball (images' rpmbuild.sh);
# the connection agent is built with Fedora's cargo macros, offline, with
# Fedora's crates.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the connection agent is built from, which
# Fedora's cargo license summary prints in the build; tools/dev's test_cargo.py checks
# that this is them.
%global crates_license (Apache-2.0 OR Apache-2.0 WITH LLVM-exception OR MIT) AND (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND MIT AND Unicode-3.0

Name:           shapebit-network
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Network: joining Wi-Fi networks and VPNs from the shell
License:        GPL-3.0-or-later AND MIT AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        network.tar.gz
BuildRequires:  cargo-rpm-macros
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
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
# The firewall, and the time, with NTS (protection).
Requires:       nftables
Requires:       chrony

%description
The connection agent, which the shell's network panel talks to: it joins
Wi-Fi networks with the password the person types, through NetworkManager,
and pairs Bluetooth devices, through BlueZ. And what protects the computer
on a network it does not trust: a firewall that lets in nothing it did not
ask for, no answering for its name, and the time from servers that prove
who they are (NTS).

%package shell
Summary:        The network in the shell: its panel, its settings, Welcome's step
License:        GPL-3.0-or-later
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Requires:       shapebit-portal-shell = %{version}-%{release}
Provides:       shell-extension(network)
Requires:       shapebit-welcome = %{version}-%{release}
# A network that asks to sign in first, as in a hotel, which NetworkManager
# finds only with a connectivity check, Fedora's (Connectivity.portal).
Requires:       NetworkManager-config-connectivity-fedora

%description shell
The network's panel, its pages of Settings, and Welcome's step that joins a
network, the shell extension qs.network: apart, so that the installer's medium
keeps the connection agent without the shell.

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
# What protects the computer, as the Makefile installs it.
install -Dm644 -t %{buildroot}%{_datadir}/network protection/firewall.nft protection/chrony.conf
install -Dm644 -t %{buildroot}%{_unitdir} protection/firewall.service protection/firewall-ssh.service
install -Dm644 protection/firewall.preset %{buildroot}%{_prefix}/lib/systemd/system-preset/50-firewall.preset
install -Dm644 protection/resolved.conf %{buildroot}%{_prefix}/lib/systemd/resolved.conf.d/10-no-answers.conf
install -Dm644 protection/chronyd.conf %{buildroot}%{_unitdir}/chronyd.service.d/10-nts.conf
# What it shows in the shell, as the Makefile installs it.
install -Dm644 -t %{buildroot}%{_datadir}/desktop/shell/network $(ls connections/*.qml connections/*.js | grep -v '/tst_') connections/qmldir
install -Dm644 connections/extension.qml %{buildroot}%{_datadir}/desktop/shell/extensions/network.qml
for po in translations/*.po; do l=$(basename $po .po); install -d %{buildroot}%{_datadir}/desktop/translations/$l
  lrelease-qt6 -silent $po -qm %{buildroot}%{_datadir}/desktop/translations/$l/network.qm; done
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
%license LICENSES/MIT.txt
%license cargo-vendor.txt
%license crates/*
%{_libexecdir}/desktop/
%{_datadir}/network/
%{_unitdir}/firewall.service
%{_unitdir}/firewall-ssh.service
%{_unitdir}/chronyd.service.d/
%{_prefix}/lib/systemd/system-preset/50-firewall.preset
%{_prefix}/lib/systemd/resolved.conf.d/

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/desktop/shell/network/
%{_datadir}/desktop/shell/extensions/network.qml
%{_datadir}/desktop/translations/*/network.qm
