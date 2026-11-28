# Portal: what applications ask of the desktop.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop
data     := $(share)/desktop

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

install: ## Install into DESTDIR
	install -Dm755 -t $(libexec) src/portal src/share-picker
	install -Dm644 system/portals.conf $(share)/xdg-desktop-portal/shapebit-portals.conf
	install -Dm644 system/shell.portal $(share)/xdg-desktop-portal/portals/shell.portal
	install -Dm644 system/portal.dbus.service $(share)/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service
	install -Dm644 system/portals.environment.conf $(usr)/lib/environment.d/60-portals.conf
# Screen sharing: Hyprland's portal asks the share picker.
	install -Dm644 system/xdph.conf $(data)/portal/hypr/xdph.conf
	install -Dm644 system/xdph.service.conf $(userunit)/xdg-desktop-portal-hyprland.service.d/10-picker.conf
