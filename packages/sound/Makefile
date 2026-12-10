# Sound: PipeWire, and the microphone's level for the shell, which is Rust.

NAME := sound
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: $(built) install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 $(PROGRAMS)/microphone-level $(libexec)/microphone-level
