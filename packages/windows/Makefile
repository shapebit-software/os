# Windows: the compositor, its layouts, workspaces, and shortcuts.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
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

# Hyprland refuses to run as root, as a CI container is, and needs a runtime
# directory even to verify its configuration, which it reads from a copy
# there, with extensions' shortcuts in shortcuts.d: SHORTCUTS, each
# NAME/shortcuts.lua, which the root's make validate passes.
SHORTCUTS ?=
validate: ## Verify the compositor configuration
	runtime=$$(mktemp -d); config=$$runtime/config; \
	mkdir -p $$config/shortcuts.d && cp compositor/*.lua $$config/ && \
	$(foreach f,$(SHORTCUTS),cp $f $$config/shortcuts.d/$(notdir $(patsubst %/shortcuts.lua,%,$(abspath $f))).lua &&) \
	chmod -R a+rX $$config && \
	if [ "$$(id -u)" = 0 ]; then \
	  chown nobody $$runtime && chmod 700 $$runtime; \
	  setpriv --reuid=nobody --regid=nobody --clear-groups env HOME=$$runtime XDG_RUNTIME_DIR=$$runtime \
	    Hyprland --verify-config --config $$config/hyprland.lua; \
	else \
	  XDG_RUNTIME_DIR=$${XDG_RUNTIME_DIR:-$$runtime} Hyprland --verify-config --config $$config/hyprland.lua; \
	fi; \
	status=$$?; rm -r $$runtime; exit $$status

# Its QML (workspaces, the module qs.windows) is linted against the shell's
# modules, which qmllint looks up in a folder named qs, as Quickshell does:
# SHELL_QML, the installed shell's, or this tree's, which the root's make lint
# and the development image pass; QML_IMPORTS adds module folders, such as
# Themes's in this tree; EXTENSION_QML, the packages of the extensions it
# imports.
SHELL_QML     ?= /usr/share/desktop/shell
QML_IMPORTS   ?=
EXTENSION_QML ?=
.PHONY: lint
lint: ## Lint this package's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(EXTENSION_QML); do ln -sfn $$p $$lint/qs/$$(sed -n 's/^module qs[.]//p' $$p/qmldir); done; \
	ln -sfn $(CURDIR)/workspaces $$lint/qs/windows; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out workspaces/tst_%,$(wildcard workspaces/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

install: ## Install into DESTDIR
	install -Dm644 -t $(data)/compositor compositor/hyprland.lua compositor/layouts.lua compositor/shortcuts.lua compositor/workspaces.lua
# What it shows in the shell: its QML, the module qs.windows, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/windows $(filter-out workspaces/extension.qml workspaces/tst_%,$(wildcard workspaces/*.qml)) workspaces/qmldir
	install -Dm644 workspaces/extension.qml $(data)/shell/extensions/windows.qml
	install -Dm644 defaults.json $(data)/shell/windows/defaults.json
	# Where extensions' packages put their shortcuts (shortcuts.lua, shortcuts.load).
	install -d $(data)/compositor/shortcuts.d
	install -Dm644 -t $(share)/wayland-sessions session/desktop.desktop
	install -Dm644 -t $(share)/glib-2.0/schemas session/window-buttons.gschema.override
	install -Dm644 -t $(userunit)/wayland-wm@.service.d session/wayland-wm@.service.d/reload.conf
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/windows.qm; done
