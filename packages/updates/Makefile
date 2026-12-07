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

# Its QML (settings, the module qs.updates) is linted against the shell's
# modules, which qmllint looks up in a folder named qs, as Quickshell does:
# SHELL_QML, the installed shell's, or this tree's, which the root's make lint
# and the development image pass; QML_IMPORTS adds module folders, such as
# Themes's in this tree; EXTENSION_QML, the packages of the extensions it
# imports.
SHELL_QML   ?= /usr/share/desktop/shell
QML_IMPORTS ?=
EXTENSION_QML ?=
.PHONY: lint
lint: ## Lint this package's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(EXTENSION_QML); do ln -sfn $$p $$lint/qs/$$(sed -n 's/^module qs[.]//p' $$p/qmldir); done; \
	ln -sfn $(CURDIR)/settings $$lint/qs/updates; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out settings/tst_%,$(wildcard settings/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

# The signature policy is the one file in /etc: containers read
# /etc/containers/policy.json instead of containers-common's in /usr, and it has
# no drop-ins (README.md).
install: ## Install into DESTDIR
	install -Dm755 updater/os-update $(usr)/libexec/os-update
	install -Dm644 -t $(systemd)/system updater/os-update@.service updater/os-rollback.service updater/os-update.timer
	install -Dm644 updater/os-update.preset $(systemd)/system-preset/50-os-update.preset
	install -Dm644 updater/os-update.tmpfiles $(usr)/lib/tmpfiles.d/os-update.conf
	install -Dm644 updater/os-update.rules $(share)/polkit-1/rules.d/50-os-update.rules
	install -Dm644 trust/release-image.pub $(share)/pki/containers/shapebit-os.pub
	# The update metadata's first root, which os-update trusts; until
	# release.py metadata-root writes it, os-update follows the tag (README.md).
	install -d $(share)/os-update
	$(if $(wildcard trust/root.json),install -Dm644 trust/root.json $(share)/os-update/root.json)
	install -Dm644 trust/shapebit-os.yaml $(share)/containers/registries.d/shapebit-os.yaml
	install -Dm644 trust/policy.json $(DESTDIR)/etc/containers/policy.json
# What it shows in the shell: its QML, the module qs.updates, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/updates $(filter-out settings/extension.qml settings/tst_%,$(wildcard settings/*.qml)) settings/qmldir
	install -Dm644 settings/extension.qml $(data)/shell/extensions/updates.qml
	install -Dm644 defaults.json $(data)/shell/updates/defaults.json
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/updates.qm; done
