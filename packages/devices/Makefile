# Devices: battery, brightness, displays, and mice and touchpads.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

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
# What it shows in the shell: its QML, the module qs.devices, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/devices $(filter-out shell/extension.qml shell/tst_%,$(wildcard shell/*.qml shell/*.js)) shell/qmldir
	install -Dm644 shell/extension.qml $(data)/shell/extensions/devices.qml
	install -Dm644 shell/defaults.json $(data)/shell/devices/defaults.json
# The power button's binding, which the compositor loads (windows/compositor/shortcuts.lua).
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/devices.lua
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/devices.qm; done
