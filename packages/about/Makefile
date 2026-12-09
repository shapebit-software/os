# About: what the computer is and runs, its storage, and its security, in
# Settings. A plain GNU Makefile: install into DESTDIR under PREFIX, and run
# this package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
data     := $(share)/desktop

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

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
	install -Dm755 storage/storage $(usr)/libexec/desktop/storage
# What it shows in the shell: its QML, the module qs.about, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/about $(filter-out settings/extension.qml settings/tst_%,$(wildcard settings/*.qml settings/*.js)) settings/qmldir
	install -Dm644 settings/extension.qml $(data)/shell/extensions/about.qml
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/about.qm; done
