# Clipboard: copied text, kept after the application it came from closes.

NAME := clipboard
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: ## Install into DESTDIR
	install -Dm644 -t $(userunit) clipboard.service
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../clipboard.service $(userunit)/graphical-session.target.wants/clipboard.service
