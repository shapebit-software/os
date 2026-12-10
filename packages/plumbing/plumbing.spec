# Plumbing: what ShapeBit's packages share in their builds: the crate their
# Rust programs build with, in Fedora's registry, which their builds take as
# they take Fedora's crates; and, in shapebit-plumbing-make, the rules that
# every package's Makefile includes (make/package.mk).
# A standard spec: Source0 is this folder as a tarball (images' rpmbuild.sh).
# The image builds and installs it before the packages that build with it
# (images/desktop/Containerfile); nothing of it is in the image.

# Not Fedora's crate generator, which reads crates in the registry as Fedora's
# rust-NAME-devel packages and refuses another name; it is for their Provides.
%global __provides_exclude_from ^%{cargo_registry}/
%global __requires_exclude_from ^%{cargo_registry}/

Name:           shapebit-plumbing
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Plumbing: what ShapeBit's Rust programs share, as a crate
License:        LGPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        plumbing.tar.gz
BuildArch:      noarch
BuildRequires:  cargo-rpm-macros
BuildRequires:  make
# No Requires: a package that builds with it has the crates of its Cargo.toml
# in its own BuildRequires, as the image's foundation takes every package's
# Requires (images/foundation/requires.sh).

%description
The crate plumbing, which ShapeBit's Rust programs build with: their words in
the person's language, the JSON lines they speak with the shell, signals, the
socket systemd passes, and Hyprland's answers.

%package make
Summary:        Plumbing: the rules every ShapeBit package's Makefile includes
License:        LGPL-3.0-or-later
Requires:       make

%description make
package.mk, which every ShapeBit package's Makefile includes: the paths, the
targets that list and test, and the installing of a shell extension, of
catalogs, and of Rust programs.

%prep
%autosetup -n plumbing

%install
%make_install PREFIX=%{_prefix}
# Its license's text in the crate, as a crate has it, from which the programs'
# packages take it as they take each crate's.
# A glob names only what exists: the crate's folder, not its LICENSE yet.
for crate in %{buildroot}%{cargo_registry}/plumbing-*/; do cp LICENSES/LGPL-3.0-or-later.txt "$crate/LICENSE"; done

%files
%license LICENSES/LGPL-3.0-or-later.txt
%{cargo_registry}/plumbing-*/

%files make
%license LICENSES/LGPL-3.0-or-later.txt
%{_datadir}/shapebit/plumbing/
