# Portal: what applications ask of the desktop. The portal backend is Rust.

NAME := portal
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: $(built) install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm755 $(PROGRAMS)/portal $(libexec)/portal
	install -Dm755 -t $(libexec) screen-sharing/share-picker
	install -Dm644 backend/portals.conf $(share)/xdg-desktop-portal/shapebit-portals.conf
	install -Dm644 backend/shell.portal $(share)/xdg-desktop-portal/portals/shell.portal
	install -Dm644 backend/portal.dbus.service $(share)/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service
	install -Dm644 backend/portals.environment.conf $(usr)/lib/environment.d/60-portals.conf
# Screen sharing: Hyprland's portal asks the share picker.
	install -Dm644 screen-sharing/xdph.conf $(data)/portal/hypr/xdph.conf
	install -Dm644 screen-sharing/xdph.service.conf $(userunit)/xdg-desktop-portal-hyprland.service.d/10-picker.conf
