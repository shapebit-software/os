# Identity: ShapeBit's identity, in place of Fedora's.
Name:           shapebit-identity
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        ShapeBit's identity: os-release, with the image's version and commit
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        identity.tar.gz
BuildArch:      noarch
BuildRequires:  make
# In place of Fedora's identity packages, whose release file, CPE, and software
# tags name Fedora, a trademark that a system made from Fedora may not carry
# (https://fedoraproject.org/wiki/Legal:Trademark_guidelines), as Fedora's
# generic-release does for remixes. It also takes over what they provide: the
# release that dnf reads as $releasever, the dist macros, and dnf's defaults.
Provides:       system-release
Provides:       system-release(%{fedora})
Provides:       system-release(releasever) = %{fedora}
Conflicts:      fedora-release
Conflicts:      fedora-release-common
Conflicts:      fedora-release-identity-basic
# What Fedora's identity package required: Fedora's repositories, at the
# image's release, and the systemd presets, which the installer medium's
# autoremove would otherwise take.
Requires:       fedora-repos(%{fedora})
Requires:       redhat-systemd-presets
# SDDM and Plymouth need the system's logos; generic-logos provides them, since
# Fedora's logos are its trademarks, which a system made from Fedora may not carry
# (https://fedoraproject.org/wiki/Legal:Trademark_guidelines). Installed with
# them, it keeps dnf from choosing fedora-logos.
Requires:       generic-logos

%description
ShapeBit's /usr/lib/os-release, with the image's version and the commit it is
built from, and the rest of a distribution's identity: its release file, CPE,
login banner, RPM dist macros, and dnf's defaults.

%prep
%autosetup -n identity

%install
%make_install FEDORA=%{fedora} IMAGE_VERSION=%{version} IMAGE_REVISION=%{?image_revision}
# One copy of each of ShapeBit's license texts, which every package that names
# it owns, so that Settings > Licenses lists it once.
install -Dm644 LICENSES/MIT.txt %{buildroot}%{_datadir}/licenses/shapebit/LICENSE-MIT.txt

%files
%dir %{_datadir}/licenses/shapebit
%license %{_datadir}/licenses/shapebit/LICENSE-MIT.txt
%{_sysconfdir}/fedora-release
%{_sysconfdir}/issue
%{_sysconfdir}/issue.d/
%{_sysconfdir}/issue.net
%{_sysconfdir}/os-release
%{_sysconfdir}/redhat-release
%{_sysconfdir}/system-release
%{_sysconfdir}/system-release-cpe
%{_prefix}/lib/fedora-release
%{_prefix}/lib/issue
%{_prefix}/lib/issue.net
%{_prefix}/lib/os-release
%{_prefix}/lib/rpm/macros.d/macros.dist
%{_prefix}/lib/system-release-cpe
%{_datadir}/dnf5/libdnf.conf.d/20-defaults.conf
