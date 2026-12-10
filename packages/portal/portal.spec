# Portal: what applications ask of the desktop.
# The portal backend is built with Fedora's cargo macros, offline, with
# Fedora's crates.

# No debuginfo package: the image carries none; the binary is stripped as usual.
%global debug_package %{nil}
# The licenses of the crates the portal backend is built from, which Fedora's
# cargo license summary prints in the build; tools/dev's test_cargo.py checks
# that this is them.
%global crates_license (Apache-2.0 OR MIT) AND (MIT OR Unlicense) AND LGPL-3.0-or-later AND MIT AND Unicode-3.0

Name:           shapebit-portal
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Portal: what applications ask of the desktop, sharing the screen too
License:        GPL-3.0-or-later AND MIT AND %{crates_license}
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        portal.tar.gz
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  cargo-rpm-macros
BuildRequires:  cargo
BuildRequires:  rust
# The crates of Cargo.toml: each crate's features that it turns on.
BuildRequires:  rust-gio+default-devel
BuildRequires:  rust-gio-unix+default-devel
BuildRequires:  rust-glib+default-devel
BuildRequires:  rust-serde_json+default-devel
# ShapeBit's own crate, which the image build installs first
# (packages/plumbing), and its crates.
BuildRequires:  shapebit-plumbing
BuildRequires:  rust-libc+default-devel
# Its helpers' catalogs, compiled (msgfmt).
BuildRequires:  gettext
# Its catalogs, compiled (lrelease).
BuildRequires:  qt6-linguist
# The share picker.
Requires:       python3
# Hyprland's portal, which backend/portals.conf picks for global shortcuts and screen
# sharing; it asks the share picker what to share (xdph.conf).
Requires:       xdg-desktop-portal-hyprland
# Its words in the person's language, as Settings chose it (shapebit-language's
# language.conf and catalogs' folder).
Requires:       shapebit-language = %{version}-%{release}
# The palette, whose accents it hands to applications (palette.json).
Requires:       shapebit-themes = %{version}-%{release}

%description
The shell's portal backend, which xdg-desktop-portal asks for everything an
application needs from the desktop but global shortcuts and secrets: opening
and saving files, settings, questions, and sharing the screen, where
Hyprland's portal shares it and the share picker asks the person, in the
shell's capture overlay, what to share.

%package shell
Summary:        The portal in the shell: the file chooser and the questions
License:        GPL-3.0-or-later
BuildArch:      noarch
Requires:       %{name} = %{version}-%{release}
Requires:       shapebit-shell = %{version}-%{release}
Provides:       shell-extension(portal)
# The person's details (qs.account) and the wallpaper that applications set (qs.wallpaper).
Requires:       shapebit-account = %{version}-%{release}
Requires:       shapebit-wallpaper-shell = %{version}-%{release}

%description shell
The shell's end of the portal backend: the file chooser and the
questions that applications ask, the shell extension qs.portal.

%prep
%autosetup -n portal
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
%{_prefix}/lib/environment.d/60-portals.conf
%{_userunitdir}/xdg-desktop-portal-hyprland.service.d/
%{_libexecdir}/shapebit/
%{_datadir}/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service
%{_datadir}/shapebit/portal/
%{_datadir}/xdg-desktop-portal/portals/shell.portal
%{_datadir}/xdg-desktop-portal/shapebit-portals.conf
%{_datadir}/shapebit/locale/*/LC_MESSAGES/portal.mo

%files shell
%license LICENSES/GPL-3.0-or-later.txt
%{_datadir}/shapebit/shell/portal/
%{_datadir}/shapebit/shell/extensions/portal.qml
%{_datadir}/shapebit/translations/*/portal.qm
