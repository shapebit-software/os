# IBM Plex Sans SC, Simplified Chinese in IBM Plex, which Fedora lacks: the
# fonts package's chains put it after IBM Plex Sans (configuration/52-desktop-fonts.conf).
# The weights the desktop draws, Regular, Medium, SemiBold, and Bold, about
# 7 MB each; a lighter weight asked for gets the nearest of them. Built and
# published by `dev external build` (packages/repositories/README.md).

%global fontdir %{_datadir}/fonts/ibm-plex-sans-sc

Name:           ibm-plex-sans-sc-fonts
Version:        1.1.0
Release:        1%{?dist}
Summary:        IBM Plex Sans SC, Simplified Chinese in IBM Plex
License:        OFL-1.1
URL:            https://github.com/IBM/plex
Source0:        %{url}/releases/download/%%40ibm%%2Fplex-sans-sc%%40%{version}/ibm-plex-sans-sc.zip#/ibm-plex-sans-sc-%{version}.zip
BuildArch:      noarch
BuildRequires:  unzip
Requires:       fontconfig

%description
IBM Plex Sans SC, the Simplified Chinese family of IBM Plex, in the weights
Regular, Medium, SemiBold, and Bold.

%prep
%autosetup -n ibm-plex-sans-sc
# Upstream's license text has Windows line ends and is executable.
sed -i 's/\r$//' LICENSE.txt
chmod 644 LICENSE.txt

%build

%install
install -d %{buildroot}%{fontdir}
for weight in Regular Medium SemiBold Bold; do
  install -pm644 fonts/complete/otf/hinted/IBMPlexSansSC-$weight.otf %{buildroot}%{fontdir}/
done

%files
%license LICENSE.txt
%{fontdir}/
