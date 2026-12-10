# The installer medium: what it holds. Its build starts from the sealed desktop
# and keeps, of ShapeBit's packages, only those this package needs, so that
# the medium fits its drive beside the payload (images/medium/Containerfile).
# A metapackage: it installs nothing of its own, so it has no sources.

Name:           shapebit-medium
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        ShapeBit's installer medium: what it boots and installs with
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
BuildArch:      noarch

# The installer, which the medium starts to.
Requires:       shapebit-installer = %{version}-%{release}
# Booting the medium: its kernel arguments, root, and boot loader; the boot
# splash, which hands the screen to the installer; and the system's identity.
Requires:       shapebit-boot = %{version}-%{release}
Requires:       shapebit-splash = %{version}-%{release}
Requires:       shapebit-identity = %{version}-%{release}
# The recovery image, which the installer puts on the installed disk's ESP
# with recovery-entry.
Requires:       shapebit-recovery = %{version}-%{release}
Requires:       shapebit-recovery-image = %{version}-%{release}
# What the installer shows and does: the system's themes and font, Wi-Fi
# through the connection agent, the encrypted home it creates, and the
# repositories the installed system takes packages from.
Requires:       shapebit-themes = %{version}-%{release}
# The installer's backdrop, the QML module ShapeBit.Wallpaper (installer.spec).
Requires:       shapebit-wallpaper = %{version}-%{release}
Requires:       shapebit-fonts = %{version}-%{release}
Requires:       shapebit-network = %{version}-%{release}
Requires:       shapebit-homes = %{version}-%{release}
Requires:       shapebit-repositories = %{version}-%{release}
# The license texts, of the medium and of the payload it carries.
Requires:       shapebit-licenses = %{version}-%{release}
# The locales that the installer offers.
Requires:       glibc-all-langpacks

%description
The installer medium: the installer, and what booting it and installing with
it needs, at the image's version.

%files
