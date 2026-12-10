# Devices: battery, brightness, displays, and mice and touchpads.

NAME := devices
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations ## Install into DESTDIR
# The power button's binding, which the compositor loads (windows/compositor/shortcuts.lua).
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/devices.lua
