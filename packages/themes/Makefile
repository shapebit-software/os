# Themes: the desktop's palette and themes, and the QML module that reads them.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests and resolver.

PREFIX  ?= /usr
DESTDIR ?=
themes  := $(DESTDIR)$(PREFIX)/share/desktop/themes
qmldir  := $(DESTDIR)$(PREFIX)/lib64/qt6/qml
envdir  := $(DESTDIR)$(PREFIX)/lib/environment.d
libexec := $(DESTDIR)$(PREFIX)/libexec/desktop
shell   := $(DESTDIR)$(PREFIX)/share/desktop/shell

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install values test-unit test-integration lint
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# The palette and the built-in themes, each as written and resolved, and the
# format, for themes to name in $schema.
install: ## Install into DESTDIR
	install -Dm644 -t $(themes) palette.toml palette.json format/theme-1.schema.json
	install -Dm644 -t $(themes)/builtin builtin/*.toml builtin/*.json
	install -Dm644 -t $(qmldir)/Themes Themes/qmldir Themes/Themes.qml Themes/Roles.qml
	install -Dm644 themes.environment.conf $(envdir)/60-themes.conf
# The person's own themes' importing, with the resolver's checks it uses.
	install -Dm755 importing/theme-import $(libexec)/theme-import
	install -Dm755 format/resolve.py $(libexec)/themes/resolve.py
# What it shows in the shell: its QML, the module qs.themes, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(shell)/themes $(filter-out shell/extension.qml shell/tst_%,$(wildcard shell/*.qml)) shell/qmldir
	install -Dm644 shell/extension.qml $(shell)/extensions/themes.qml
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(DESTDIR)$(PREFIX)/share/desktop/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(DESTDIR)$(PREFIX)/share/desktop/translations/$$l/themes.qm; done
	# Its helpers' words in each language, compiled (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(DESTDIR)$(PREFIX)/share/desktop/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(DESTDIR)$(PREFIX)/share/desktop/locale/$$l/LC_MESSAGES/themes.mo $$po; done

values: ## Resolve the palette and the built-in themes into their JSON (palette.json, builtin/*.json)
	python3 format/resolve.py

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# Its QML is linted: the module Themes, and the extension's (shell, the module
# qs.themes) against the shell's modules, which qmllint looks up in a folder
# named qs, as Quickshell does: SHELL_QML, the installed shell's, or this
# tree's, which the root's make lint and the development image pass;
# QML_IMPORTS adds module folders; EXTENSION_QML, the packages of the
# extensions it imports.
SHELL_QML     ?= /usr/share/desktop/shell
QML_IMPORTS   ?=
EXTENSION_QML ?=
lint: ## Lint this package's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(EXTENSION_QML); do ln -sfn $$p $$lint/qs/$$(sed -n 's/^module qs[.]//p' $$p/qmldir); done; \
	ln -sfn $(CURDIR)/shell $$lint/qs/themes; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint -I $(CURDIR) $(addprefix -I ,$(QML_IMPORTS)) \
	  $(wildcard Themes/*.qml shell/*.qml); \
	status=$$?; rm -r $$lint; exit $$status
