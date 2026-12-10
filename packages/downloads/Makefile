# Downloads: the one queue of what the desktop downloads and installs.

NAME := downloads
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm755 -t $(libexec) downloads
	$(call install-units,$(userunit),downloads.service)
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../shapebit-downloads.service $(userunit)/graphical-session.target.wants/shapebit-downloads.service
