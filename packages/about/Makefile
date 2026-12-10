# About: what the computer is and runs, its storage, and its security, in
# Settings.

NAME := about
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 storage/storage $(libexec)/storage
