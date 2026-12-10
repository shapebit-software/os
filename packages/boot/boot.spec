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
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# The base image ships only GRUB; bootc installs systemd-boot from this package,
# and the *.signed copy in it when present: this package's, signed from exactly
# that version. Requires with a macro are left out of what the image build
# installs first (images/desktop/Containerfile).
Requires:       systemd-boot-unsigned
Requires:       systemd-boot-unsigned = %{systemd_boot}
# The disk's keys: disk-keys in the initrd, through dracut, and computer-key,
# which Settings asks for a new recovery key through pkexec:
# systemd-cryptenroll, cryptsetup, jq, polkit.
Requires:       systemd-udev
Requires:       cryptsetup
Requires:       dracut
Requires:       jq
# keyctl: disk-keys reads the key the person typed (disk-keys).
Requires:       keyutils
Requires:       polkit
Requires:       python3

%description
Kernel arguments, the composefs root, systemd-boot signed with ShapeBit's
key, the certificate that the person enrolls, the EFI shim on the disk, and
the disk's keys: its TPM2 slot, which follows the PCR key, and new recovery
keys.

%prep
%autosetup -n boot

%install
%make_install
# systemd-boot, signed with ShapeBit's key, and the certificate that the person
# enrolls in shim's MOK manager (esp/esp-shim).
install -Dm644 %{signed_dir}/systemd-bootx64.efi.signed %{buildroot}%{_prefix}/lib/systemd/boot/efi/systemd-bootx64.efi.signed
install -Dm644 %{signed_dir}/enroll-this-key.cer %{buildroot}%{_datadir}/secureboot/enroll-this-key.cer

%files
%license LICENSES/GPL-3.0-or-later.txt
%license LICENSES/MIT.txt
%{_prefix}/lib/bootc/kargs.d/10-console.toml
%{_prefix}/lib/bootc/kargs.d/20-root.toml
%{_prefix}/lib/bootc/kargs.d/40-initrd.toml
%{_prefix}/lib/dracut/modules.d/90shapebit-disk-keys/
%{_prefix}/lib/dracut/modules.d/90shapebit-esp-guard/
%{_prefix}/lib/dracut/modules.d/90shapebit-handover/
%{_prefix}/lib/dracut/modules.d/90shapebit-nvpcr/
%{_prefix}/lib/dracut/dracut.conf.d/90-initrd.conf
%{_prefix}/lib/dracut/small-initrd.conf
%{_prefix}/lib/composefs/
%{_prefix}/lib/systemd/boot/efi/systemd-bootx64.efi.signed
%{_prefix}/lib/systemd/system-preset/50-disks.preset
%{_libexecdir}/shapebit/esp-shim
%{_libexecdir}/shapebit/computer-key
%{_datadir}/polkit-1/actions/software.shapebit.computer-key.policy
%{_datadir}/secureboot/
