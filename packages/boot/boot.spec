# Boot: kernel arguments, the composefs root, systemd-boot, and the EFI shim.
# Build it with --define "systemd_boot VERSION-RELEASE" --define "signed_dir SIGNED",
# where SIGNED holds systemd-bootx64.efi.signed, signed from systemd-boot-unsigned at
# version systemd_boot, and enroll-this-key.cer, the certificate that signed it. Only
# these signed and public files reach the package; the key stays in the build
# (images/desktop/Containerfile).
Name:           shapebit-boot
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Boot: kernel arguments, the composefs root, systemd-boot, and the EFI shim
License:        GPL-3.0-or-later AND MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        boot.tar.gz
BuildArch:      noarch
BuildRequires:  make
# The base image ships only GRUB; bootc installs systemd-boot from this package,
# and the *.signed copy in it when present: this package's, signed from exactly
# that version. Requires with a macro are left out of what the image build
# installs first (images/desktop/Containerfile).
Requires:       systemd-boot-unsigned
Requires:       systemd-boot-unsigned = %{systemd_boot}

%description
Kernel arguments, the composefs root, systemd-boot signed with ShapeBit's
key, the certificate that the person enrolls, and the EFI shim on the disk.

%prep
%autosetup -n boot

%install
%make_install
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/GPL-3.0-or-later.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt
# systemd-boot, signed with ShapeBit's key, and the certificate that the person
# enrolls in shim's MOK manager (esp-shim).
install -Dm644 %{signed_dir}/systemd-bootx64.efi.signed %{buildroot}%{_prefix}/lib/systemd/boot/efi/systemd-bootx64.efi.signed
install -Dm644 %{signed_dir}/enroll-this-key.cer %{buildroot}%{_datadir}/secureboot/enroll-this-key.cer

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-GPL-3.0-or-later.txt
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_prefix}/lib/bootc/kargs.d/10-console.toml
%{_prefix}/lib/bootc/kargs.d/20-root.toml
%{_prefix}/lib/composefs/
%{_prefix}/lib/systemd/boot/efi/systemd-bootx64.efi.signed
%{_libexecdir}/esp-shim
%{_datadir}/secureboot/
