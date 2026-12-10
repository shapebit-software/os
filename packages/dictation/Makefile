# Dictation: speech written into the application in use. Its program,
# dictate, is Rust.

NAME := dictation
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: $(built) install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 $(PROGRAMS)/dictate $(libexec)/dictate
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/dictation.lua
