# Boot: kernel arguments, the composefs root, systemd-boot, and the EFI shim.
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
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

install: ## Install into DESTDIR
	install -Dm644 -t $(usr)/lib/bootc/kargs.d system/10-console.toml system/20-root.toml
	install -Dm644 system/setup-root-conf.toml $(usr)/lib/composefs/setup-root-conf.toml
	install -Dm755 src/esp-shim $(usr)/libexec/esp-shim
