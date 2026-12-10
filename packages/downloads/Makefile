# Downloads: the one queue of what the desktop downloads and installs.

NAME := downloads
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell install-translations install-gettext ## Install into DESTDIR
	install -Dm755 -t $(libexec) downloads
	install -Dm644 -t $(userunit) downloads.service
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../downloads.service $(userunit)/graphical-session.target.wants/downloads.service
