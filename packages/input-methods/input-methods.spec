# Input methods: Fcitx5 in the session, for every key typed into a text field.
Name:           shapebit-input-methods
Version:        %{?image_version}%{!?image_version:0}
Release:        1%{?dist}
Summary:        Input methods: Fcitx5 in the session, for Chinese, Japanese, and Korean
License:        MIT
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
Source0:        input-methods.tar.gz
BuildArch:      noarch
BuildRequires:  make
# What every package's Makefile does alike (packages/plumbing).
BuildRequires:  shapebit-plumbing-make
BuildRequires:  systemd-rpm-macros
# Fcitx5, with pinyin for Chinese, Mozc for Japanese, and Hangul for Korean,
# which all convert on this computer; Qt and GTK applications reach it
# through Wayland's text input, and through its modules where that is missing.
Requires:       fcitx5
Requires:       fcitx5-chinese-addons
Requires:       fcitx5-mozc
Requires:       fcitx5-hangul
Requires:       fcitx5-qt-qt6gui
Requires:       fcitx5-gtk3
Requires:       fcitx5-gtk4

%description
Fcitx5 runs with the session: every key typed into a text field passes
through it, and pinyin, Mozc, and Hangul turn what is typed into Chinese,
Japanese, and Korean. Its own switching keys
are off, so that the desktop's one list of keyboards, switched with
Super+Space, chooses among layouts and input methods alike, and nothing
typed is sent to a server.

%prep
%autosetup -n input-methods

%install
%make_install

%files
%license LICENSES/MIT.txt
%{_userunitdir}/shapebit-input-methods.service
%{_userunitdir}/dbus-org.fcitx.Fcitx5.service
%{_userunitdir}/graphical-session.target.wants/
%{_prefix}/lib/environment.d/60-input-methods.conf
%{_datadir}/shapebit/input-methods/
