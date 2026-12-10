# Recovery: the recovery image's menu, and its boot entry.

NAME := recovery
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: ## Install into DESTDIR
	# The menu, which dracut puts in the recovery image's initrd.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90recovery menu/module-setup.sh menu/recovery
	install -Dm644 -t $(usr)/lib/dracut/modules.d/90recovery menu/recovery.service menu/recovery.target
	# Its boot entry, kept at each start; enabled in /usr, so that updated
	# systems run it too.
	install -Dm755 entry/recovery-entry $(usr)/libexec/shapebit/recovery-entry
	install -Dm644 entry/recovery-entry.service $(systemd)/system/recovery-entry.service
	install -d $(systemd)/system/multi-user.target.wants
	ln -sf ../recovery-entry.service $(systemd)/system/multi-user.target.wants/recovery-entry.service
