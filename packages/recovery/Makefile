# Recovery: the recovery image's menu, and its boot entry.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
systemd  := $(usr)/lib/systemd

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
	# The menu, which dracut puts in the recovery image's initrd.
	install -Dm755 -t $(usr)/lib/dracut/modules.d/90recovery menu/module-setup.sh menu/recovery
	install -Dm644 -t $(usr)/lib/dracut/modules.d/90recovery menu/recovery.service menu/recovery.target
	# Its boot entry, kept at each start; enabled in /usr, so that updated
	# systems run it too.
	install -Dm755 entry/recovery-entry $(usr)/libexec/recovery-entry
	install -Dm644 entry/recovery-entry.service $(systemd)/system/recovery-entry.service
	install -d $(systemd)/system/multi-user.target.wants
	ln -sf ../recovery-entry.service $(systemd)/system/multi-user.target.wants/recovery-entry.service
