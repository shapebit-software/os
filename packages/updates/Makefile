# Updates: os-update, its timer, who may run it, and which updates it accepts.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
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
	install -Dm755 updater/os-update $(usr)/libexec/os-update
	install -Dm644 -t $(systemd)/system updater/os-update@.service updater/os-rollback.service updater/os-update.timer
	install -Dm644 updater/os-update.preset $(systemd)/system-preset/50-os-update.preset
	install -Dm644 updater/os-update.tmpfiles $(usr)/lib/tmpfiles.d/os-update.conf
	install -Dm644 updater/os-update.rules $(share)/polkit-1/rules.d/50-os-update.rules
	# The update metadata's first root, which os-update trusts (README.md);
	# release.py metadata-root writes it, and Candidate drafts no release without it.
	install -d $(share)/os-update
	$(if $(wildcard updater/root.json),install -Dm644 updater/root.json $(share)/os-update/root.json)
# What it shows in the shell: its QML, the module qs.updates, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/updates $(filter-out settings/extension.qml settings/tst_%,$(wildcard settings/*.qml settings/*.js)) settings/qmldir
	install -Dm644 settings/extension.qml $(data)/shell/extensions/updates.qml
	install -Dm644 defaults.json $(data)/shell/updates/defaults.json
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/updates.qm; done
