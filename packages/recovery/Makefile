# Recovery: the recovery image's menu, and its boot entry.

NAME := recovery
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: ## Install into DESTDIR
	# The menu, which dracut puts in the recovery image's initrd.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90shapebit-recovery menu/module-setup.sh menu/recovery
	$(call install-units,$(usr)/lib/dracut/modules.d/90shapebit-recovery,menu/recovery.service menu/recovery.target)
	# Its boot entry, kept at each start; enabled in /usr, so that updated
	# systems run it too.
	install -Dm755 entry/recovery-entry $(usr)/libexec/shapebit/recovery-entry
	$(call install-units,$(systemd)/system,entry/recovery-entry.service)
	install -d $(systemd)/system/multi-user.target.wants
	ln -sf ../shapebit-recovery-entry.service $(systemd)/system/multi-user.target.wants/shapebit-recovery-entry.service
