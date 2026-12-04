# Fonts: the system's font chains, IBM Plex, then Noto, then emoji, and the
# person's choice of them in Settings (shell, the extension qs.fonts).
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
conf     := 52-desktop-fonts.conf
shell    := $(usr)/share/desktop/shell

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

# fontconfig's way: the rules in conf.avail, turned on by a link in conf.d.
install: ## Install into DESTDIR
	install -Dm644 $(conf) $(usr)/share/fontconfig/conf.avail/$(conf)
	install -d $(DESTDIR)/etc/fonts/conf.d
	ln -sf $(PREFIX)/share/fontconfig/conf.avail/$(conf) $(DESTDIR)/etc/fonts/conf.d/$(conf)
	install -Dm644 -t $(usr)/share/glib-2.0/schemas desktop-fonts.gschema.override
# What it shows in the shell: its QML, the module qs.fonts, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(shell)/fonts $(filter-out shell/extension.qml shell/tst_%,$(wildcard shell/*.qml shell/*.js)) \
	  shell/qmldir shell/defaults.json
	install -Dm644 shell/extension.qml $(shell)/extensions/fonts.qml
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(usr)/share/desktop/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(usr)/share/desktop/translations/$$l/fonts.qm; done

# Its extension's QML (shell, the module qs.fonts) is linted against the
# shell's modules, which qmllint looks up in a folder named qs, as Quickshell
# does: SHELL_QML, the installed shell's, or this tree's, which the root's
# make lint and the development image pass; QML_IMPORTS adds module folders;
# EXTENSION_QML, the packages of the extensions it imports.
SHELL_QML     ?= /usr/share/desktop/shell
QML_IMPORTS   ?=
EXTENSION_QML ?=
.PHONY: lint
lint: ## Lint this package's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(EXTENSION_QML); do ln -sfn $$p $$lint/qs/$$(sed -n 's/^module qs[.]//p' $$p/qmldir); done; \
	ln -sfn $(CURDIR)/shell $$lint/qs/fonts; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out shell/tst_%,$(wildcard shell/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status
