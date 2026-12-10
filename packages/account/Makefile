# The account: the system menu, picture, password, and admin prompt.

NAME := account
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 recovery/recovery-key $(libexec)/recovery-key
