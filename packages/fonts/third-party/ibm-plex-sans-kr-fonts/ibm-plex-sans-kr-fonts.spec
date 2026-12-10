# IBM Plex Sans KR, Korean in IBM Plex, which Fedora lacks: every modern
# Hangul syllable, but no Hanja, which come from the fonts after it. The
# fonts package's chains put it after IBM Plex Sans, and first for Korean
# text (configuration/52-desktop-fonts.conf). The weights the desktop draws, Regular,
# Medium, SemiBold, and Bold, about 1 MB each; a lighter weight asked for
# gets the nearest of them. Built and published by `dev external build`
# (packages/repositories/README.md).

%global fontdir %{_datadir}/fonts/ibm-plex-sans-kr

Name:           ibm-plex-sans-kr-fonts
Version:        1.1.0
Release:        1%{?dist}
Summary:        IBM Plex Sans KR, Korean in IBM Plex
License:        OFL-1.1
URL:            https://github.com/IBM/plex
Source0:        %{url}/releases/download/%%40ibm%%2Fplex-sans-kr%%40%{version}/ibm-plex-sans-kr.zip#/ibm-plex-sans-kr-%{version}.zip
BuildArch:      noarch
BuildRequires:  unzip
Requires:       fontconfig

%description
IBM Plex Sans KR, the Korean family of IBM Plex, in the weights Regular,
Medium, SemiBold, and Bold.

%prep
%autosetup -n ibm-plex-sans-kr
# Upstream's license text may have Windows line ends and be executable.
sed -i 's/\r$//' LICENSE.txt
chmod 644 LICENSE.txt

%build

%install
install -d %{buildroot}%{fontdir}
for weight in Regular Medium SemiBold Bold; do
  install -pm644 fonts/complete/otf/IBMPlexSansKR-$weight.otf %{buildroot}%{fontdir}/
done

%files
%license LICENSE.txt
%{fontdir}/
