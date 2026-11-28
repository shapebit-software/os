# Updates: os-update, its timer, who may run it, and which updates it accepts.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

# The signature policy is the one file in /etc: containers read
# /etc/containers/policy.json instead of containers-common's in /usr, and it has
# no drop-ins (README.md).
install: ## Install into DESTDIR
	install -Dm755 src/os-update $(usr)/libexec/os-update
	install -Dm644 -t $(systemd)/system system/os-update@.service system/os-update.timer
	install -Dm644 system/os-update.preset $(systemd)/system-preset/50-os-update.preset
	install -Dm644 system/os-update.tmpfiles $(usr)/lib/tmpfiles.d/os-update.conf
	install -Dm644 system/os-update.rules $(share)/polkit-1/rules.d/50-os-update.rules
	install -Dm644 data/release-image.pub $(share)/pki/containers/shapebit-os.pub
	install -Dm644 system/shapebit-os.yaml $(share)/containers/registries.d/shapebit-os.yaml
	install -Dm644 system/policy.json $(DESTDIR)/etc/containers/policy.json
