# Repositories: where packages come from, and dnf's settings.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share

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
	install -Dm644 system/no-weak-deps.conf $(share)/dnf5/libdnf.conf.d/50-no-weak-deps.conf
	install -Dm644 system/no-countme.repo $(share)/dnf5/repos.override.d/50-no-countme.repo
	install -Dm644 -t $(share)/dnf5/repos.d system/hyprland.repo system/third-party.repo
	install -Dm644 data/third-party.asc $(share)/pki/rpm-gpg/third-party.asc
