# Recovery: the recovery image's menu, and its boot entry. The image itself,
# a UKI signed with the Secure Boot key, is built from the installed system,
# whose initrd modules it needs, so it is the subpackage image, built only
# with --define "recovery_uki UKI" (images/desktop/Containerfile).
Name:           shapebit-recovery
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Recovery: the recovery image's menu, and its boot entry
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        recovery.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
# The menu's initrd: dracut, cryptsetup, systemd-cryptenroll, btrfs.
Requires:       dracut
Requires:       cryptsetup
Requires:       systemd-udev
Requires:       btrfs-progs

%description
The recovery image's menu, which starts the previous release, or, with the
recovery key, checks the disk, lets the TPM open it again, or opens a shell;
and the service that keeps the image on the EFI System Partition.

%if %{defined recovery_uki}
%package image
Summary:        Recovery: the recovery image, signed
Requires:       %{name} = %{version}-%{release}

%description image
The recovery image: a UKI with the menu's initrd, signed with ShapeBit's
Secure Boot key; its PCR values carry no signature, so the TPM never opens
the disk in it.
%endif

%prep
%autosetup -n recovery

%install
%make_install
%if %{defined recovery_uki}
install -Dm644 %{recovery_uki} %{buildroot}%{_prefix}/lib/shapebit/recovery/recovery.efi
%endif

%files
%license LICENSES/GPL-3.0-or-later.txt
%{_prefix}/lib/dracut/modules.d/90shapebit-recovery/
%{_libexecdir}/shapebit/recovery-entry
%{_prefix}/lib/systemd/system/shapebit-recovery-entry.service
%{_prefix}/lib/systemd/system/multi-user.target.wants/shapebit-recovery-entry.service

%if %{defined recovery_uki}
%files image
%license LICENSES/GPL-3.0-or-later.txt
%{_prefix}/lib/shapebit/recovery/
%endif
