# Apps: Flathub, the built-in apps, and installing and updating apps.

NAME := apps
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm755 -t $(libexec) flatpak/app flatpak/app-catalog
	install -Dm644 -t $(data)/browsers flatpak/fedora.filter
	$(call install-units,$(userunit),flatpak/app-update.service flatpak/app-update.timer)
	install -d $(userunit)/timers.target.wants
	ln -sf ../shapebit-app-update.timer $(userunit)/timers.target.wants/shapebit-app-update.timer
	install -Dm644 flatpak/flathub.flatpakrepo $(share)/flatpak/remotes.d/flathub.flatpakrepo
	install -Dm644 shapebit-mimeapps.list $(share)/applications/shapebit-mimeapps.list
	# New Distrobox containers start from Fedora's toolbox image of this Fedora
	# version, rather than its latest.
	install -d $(share)/distrobox
	echo 'container_image_default="registry.fedoraproject.org/fedora-toolbox:$(or $(FEDORA),$(error FEDORA is not set))"' \
	  >$(share)/distrobox/distrobox.conf
