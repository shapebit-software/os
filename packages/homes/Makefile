# Homes: each person's encrypted home (systemd-homed).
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
	install -Dm644 storage.conf $(systemd)/homed.conf.d/10-storage.conf
	install -Dm644 selinux-labels.conf $(systemd)/system/systemd-homed.service.d/10-selinux-labels.conf
	install -Dm755 sizes/home-sizes $(usr)/libexec/home-sizes
	install -Dm644 -t $(systemd)/system sizes/home-sizes.service sizes/home-sizes.timer
	install -Dm644 sizes/user-sizes.conf $(systemd)/system/user@.service.d/10-home-sizes.conf
	install -Dm644 homes.preset $(systemd)/system-preset/50-homes.preset
	install -Dm644 sizes/home-sizes.preset $(systemd)/system-preset/50-home-sizes.preset
