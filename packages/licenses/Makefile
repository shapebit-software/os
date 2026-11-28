# Licenses: Settings > Licenses, and the notices some packages lack.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop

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
	install -Dm755 -t $(libexec) src/licenses
# The texts that no source RPM of their package holds (tools/notices.py).
	for f in $$(cd data/notices && find . -type f); do install -Dm644 data/notices/$$f $(share)/licenses/$$f; done
