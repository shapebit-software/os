# User extensions: the person's own extensions, apart from the shell.
# A standard spec: Source0 is this folder as a tarball (images' rpmbuild.sh);
# the host is built with Fedora's cargo macros, offline, with Fedora's crates.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the host is built from, which Fedora's cargo
# license summary prints in the build; tools/dev's test_cargo.py checks that
# this is them.
%global crates_license (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND MIT

Name:           shapebit-user-extensions
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        User extensions: the person's own extensions, apart from the shell
License:        GPL-3.0-or-later AND LGPL-3.0-or-later AND MIT AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        user-extensions.tar.gz
BuildRequires:  cargo-rpm-macros
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# %%{python3_sitelib}, where the SDK goes.
BuildRequires:  python3-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-serde_json+default-devel
# What it shows in the shell (bridge/extension.qml).
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(user-extensions)
# Each extension runs in bubblewrap, within a systemd scope's limits; the
# host posts their notifications with gdbus.
Requires:       bubblewrap
Requires:       systemd
Requires:       glib2
# The helper for those who write one, and the example, are Python.
Requires:       python3

%description
The person's own extensions, apart from the shell: extension-host runs each
one that is on in a sandbox, with only what it was given, checks what it
says, and gives the shell its items, panels, and settings, which the shell
draws.

%prep
%autosetup -n user-extensions
%cargo_prep

%build
%cargo_build
%{cargo_license_summary}
# The crates it is built from: their list, from which rpm's cargo generator
# gives the package's Provides: bundled(crate(...)) for the SBOM.
%cargo_vendor_manifest

%install
install -Dm755 target/rpm/extension-host %{buildroot}%{_libexecdir}/desktop/extension-host
install -Dm644 -t %{buildroot}%{_userunitdir} extension-host.service
install -d %{buildroot}%{_userunitdir}/graphical-session.target.wants
ln -sf ../extension-host.service %{buildroot}%{_userunitdir}/graphical-session.target.wants/extension-host.service
# What it shows in the shell, and what is for those who write one, as the
# Makefile installs them.
install -Dm644 -t %{buildroot}%{_datadir}/desktop/shell/userextensions bridge/*.qml bridge/*.js bridge/qmldir
rm %{buildroot}%{_datadir}/desktop/shell/userextensions/extension.qml %{buildroot}%{_datadir}/desktop/shell/userextensions/tst_*.qml
install -Dm644 bridge/extension.qml %{buildroot}%{_datadir}/desktop/shell/extensions/user-extensions.qml
for po in translations/*.po; do l=$(basename $po .po); install -d %{buildroot}%{_datadir}/desktop/translations/$l
  lrelease-qt6 -silent $po -qm %{buildroot}%{_datadir}/desktop/translations/$l/user-extensions.qm; done
install -Dm644 -t %{buildroot}%{python3_sitelib} sdk/desktop_extension.py
install -Dm644 -t %{buildroot}%{_datadir}/desktop/extension-example example/manifest.json
install -Dm755 -t %{buildroot}%{_datadir}/desktop/extension-example example/counter.py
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
%{_libexecdir}/desktop/extension-host
%{_userunitdir}/extension-host.service
%{_userunitdir}/graphical-session.target.wants/extension-host.service
%{_datadir}/desktop/shell/userextensions/
%{_datadir}/desktop/shell/extensions/user-extensions.qml
%{_datadir}/desktop/translations/*/user-extensions.qm
%{_datadir}/desktop/extension-example/
%pycached %{python3_sitelib}/desktop_extension.py
