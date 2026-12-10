# Capture: screenshots, screen and voice recordings, and the camera.

NAME := capture
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 -t $(libexec) camera/camera silence/skip-silence
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/capture.lua
