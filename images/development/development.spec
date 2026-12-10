# The development image: what it holds beyond the foundation and what the
# packages build with, as desktop.spec says the desktop's. Its code, dev
# (tools/dev) and testkit (testkit/), runs from the tree, so this lists only
# what they run with. The image installs these Requires (Containerfile, through
# images/foundation/requires.sh), and `make validate` checks that each still
# exists. A metapackage: it installs nothing of its own, so it has no sources.

Name:           shapebit-development
Version:        0
Release:        1%{?dist}
Summary:        ShapeBit's development image: what dev and the tests run with
License:        GPL-3.0-or-later
URL:            https://github.com/shapebit-software/os
Vendor:         ShapeBit
BuildArch:      noarch

# Building and packaging: rpmspec and rpmbuild, the license notices' tool,
# which unpacks RPMs (cpio), OpenSSL for the signing keys, xz for the media,
# and skopeo for the registries and the update registry.
Requires:       git
Requires:       make
Requires:       python3
Requires:       rpm-build
Requires:       cpio
Requires:       openssl
Requires:       xz
Requires:       skopeo
# The client of a host's Docker, with BuildKit's (dev container); Podman,
# already in the foundation, is the client of a host's Podman.
Requires:       docker-cli
Requires:       docker-buildx
# make watch's file events.
Requires:       inotify-tools

# dev lint and validate: pyflakes, rustfmt, and qmllint read the files; reuse
# checks every file's license, and license-validate each spec's License.
Requires:       bash
Requires:       python3-pyflakes
Requires:       rustfmt
Requires:       qt6-qtdeclarative-devel
Requires:       reuse
Requires:       license-validate

# Translations: lupdate writes the packages' catalogs from their QML, and
# msgfmt checks them (packages/language/README.md).
Requires:       qt6-linguist
Requires:       gettext

# testkit: pytest, and a bus of their own for dbusmock's made-up services;
# QML's test runner (qt6-qtdeclarative-devel, above), ffmpeg for the
# recordings, and the ChatGPT tests' signed identities.
Requires:       python3-pytest
Requires:       dbus-daemon
Requires:       python3-dbusmock
Requires:       ffmpeg-free
Requires:       python3-jwt
Requires:       python3-cryptography
# Testinfra, for the system tests' view of a machine.
Requires:       python3-pytest-testinfra
# The wallpaper's JPEGs and their measuring, and its test.
Requires:       python3-pillow
Requires:       python3-jsonschema
# The update metadata: os-update's tests and the update test sign it as a
# release does (packages/updates/third-party/python-tuf/).
Requires:       python3-tuf
# The wallpaper's clips, which QML lint reads (Wallpaper/Clip.qml).
Requires:       qt6-qtmultimedia
# The end-to-end tests: isotovideo, openQA's test engine, with Inline::Python
# for the Python modules.
Requires:       os-autoinst
Requires:       perl-Inline-Python
# The machines (testkit/machines.py), which the system tests and
# make vm run: QEMU with Secure Boot firmware and a software TPM; for vm, in a
# window that the host's GPU renders for, through virglrenderer, which
# virtio-gpu-gl brings; it plays and records through the host's PipeWire and
# borrows its USB devices. SSH into the machines.
Requires:       qemu-system-x86-core
Requires:       qemu-device-display-virtio-vga
Requires:       qemu-device-display-virtio-vga-gl
Requires:       qemu-device-display-virtio-gpu-gl
Requires:       qemu-img
Requires:       qemu-ui-gtk
Requires:       qemu-ui-opengl
Requires:       qemu-audio-pipewire
Requires:       qemu-device-usb-host
Requires:       edk2-ovmf
Requires:       swtpm
Requires:       openssh-clients
# The simulator's hidden display (tools/dev/simulator): Mutter with no screen,
# whose virtual monitor the compositor runs in, as in a window, for the shots;
# its Wayland is new enough for Hyprland, as Weston's and cage's are not.
Requires:       mutter

%description
ShapeBit's development image: what dev and the tests run with, beyond the
foundation and what the packages build with.

%files
