# Boot: kernel arguments, the composefs root, systemd-boot, the EFI shim, and
# the disk's keys.

NAME := boot
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: ## Install into DESTDIR
	install -Dm644 -t $(usr)/lib/bootc/kargs.d kargs/10-console.toml kargs/20-root.toml kargs/40-initrd.toml
	# disk-keys, which dracut puts in the initrd.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90shapebit-disk-keys disk-keys/module-setup.sh disk-keys/disk-keys
	$(call install-units,$(usr)/lib/dracut/modules.d/90shapebit-disk-keys,disk-keys/disk-keys.service)
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90shapebit-esp-guard esp/module-setup.sh esp/esp-guard
	# The handover image's initrd (images/handover), only when asked for.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90shapebit-handover handover/module-setup.sh handover/handover
	$(call install-units,$(usr)/lib/dracut/modules.d/90shapebit-handover,handover/handover.service handover/handover.target)
	# What the initrd holds, and systemd's NvPCRs, which only it initializes.
	install -Dm644 initrd/initrd.conf $(usr)/lib/dracut/dracut.conf.d/90-initrd.conf
	install -Dm644 initrd/small-initrd.conf $(usr)/lib/dracut/small-initrd.conf
	install -Dm644 disk/disks.preset $(systemd)/system-preset/50-disks.preset
	install -Dm755 initrd/nvpcr-module.sh $(usr)/lib/dracut/modules.d/90shapebit-nvpcr/module-setup.sh
	install -Dm644 disk/setup-root-conf.toml $(usr)/lib/composefs/setup-root-conf.toml
	install -Dm755 esp/esp-shim $(usr)/libexec/shapebit/esp-shim
	install -Dm755 computer-key/computer-key $(usr)/libexec/shapebit/computer-key
	install -Dm644 computer-key/computer-key.policy $(share)/polkit-1/actions/software.shapebit.computer-key.policy
