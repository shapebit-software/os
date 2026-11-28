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
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

install: ## Install into DESTDIR
	install -Dm644 system/storage.conf $(systemd)/homed.conf.d/10-storage.conf
	install -Dm644 system/selinux-labels.conf $(systemd)/system/systemd-homed.service.d/10-selinux-labels.conf
