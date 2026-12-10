# Fonts: the system's font chains, IBM Plex, then Noto, then emoji, and the
# person's choice of them in Settings (shell, the extension qs.fonts).

NAME := fonts
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

conf := 52-desktop-fonts.conf

# fontconfig's way: the rules in conf.avail, turned on by a link in conf.d.
install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm644 configuration/$(conf) $(share)/fontconfig/conf.avail/$(conf)
	install -d $(DESTDIR)/etc/fonts/conf.d
	ln -sf $(PREFIX)/share/fontconfig/conf.avail/$(conf) $(DESTDIR)/etc/fonts/conf.d/$(conf)
	install -Dm644 -t $(share)/glib-2.0/schemas configuration/desktop-fonts.gschema.override
