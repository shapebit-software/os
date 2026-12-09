# Boot: kernel arguments, the composefs root, systemd-boot, the EFI shim, and
# the disk's keys.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

install: ## Install into DESTDIR
	install -Dm644 -t $(usr)/lib/bootc/kargs.d kargs/10-console.toml kargs/20-root.toml kargs/40-initrd.toml
	# disk-keys, which dracut puts in the initrd.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90disk-keys disk-keys/module-setup.sh disk-keys/disk-keys
	install -Dm644 -t $(usr)/lib/dracut/modules.d/90disk-keys disk-keys/disk-keys.service
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90esp-guard esp-guard/module-setup.sh esp-guard/esp-guard
	# The handover image's initrd (images/handover), only when asked for.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90handover handover/module-setup.sh handover/handover
	install -Dm644 -t $(usr)/lib/dracut/modules.d/90handover handover/handover.service handover/handover.target
	# What the initrd holds, and systemd's NvPCRs, which only it initializes.
	install -Dm644 initrd.conf $(usr)/lib/dracut/dracut.conf.d/90-initrd.conf
	install -Dm644 small-initrd.conf $(usr)/lib/dracut/small-initrd.conf
	install -Dm644 disks.preset $(usr)/lib/systemd/system-preset/50-disks.preset
	install -Dm755 nvpcr-module.sh $(usr)/lib/dracut/modules.d/90nvpcr/module-setup.sh
	install -Dm644 setup-root-conf.toml $(usr)/lib/composefs/setup-root-conf.toml
	install -Dm755 esp-shim $(usr)/libexec/esp-shim
	install -Dm755 computer-key/computer-key $(usr)/libexec/computer-key
	install -Dm644 computer-key/computer-key.policy $(usr)/share/polkit-1/actions/software.shapebit.computer-key.policy
