# Updates: os-update, its timer, who may run it, and which updates it accepts.

NAME := updates
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 updater/os-update $(usr)/libexec/shapebit/os-update
	$(call install-units,$(systemd)/system,updater/os-update@.service updater/os-rollback.service updater/os-update.timer)
	install -Dm644 updater/os-update.preset $(systemd)/system-preset/50-os-update.preset
	install -Dm644 updater/os-update.tmpfiles $(usr)/lib/tmpfiles.d/shapebit-os-update.conf
	install -Dm644 updater/os-update.rules $(share)/polkit-1/rules.d/50-os-update.rules
	# The update metadata's first root, which os-update trusts (README.md);
	# release.py metadata-root writes it, and Candidate drafts no release without it.
	install -d $(data)/os-update
	$(if $(wildcard updater/root.json),install -Dm644 updater/root.json $(data)/os-update/root.json)
