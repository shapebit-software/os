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
# there, with features' shortcuts in shortcuts.d: SHORTCUTS, each
# FEATURE/shortcuts.lua, which the root's make validate passes.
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

install: ## Install into DESTDIR
	install -Dm644 -t $(data)/compositor compositor/hyprland.lua compositor/layouts.lua compositor/shortcuts.lua compositor/workspaces.lua
	# Where features' packages put their shortcuts (shortcuts.lua, shortcuts.load).
	install -d $(data)/compositor/shortcuts.d
	install -Dm644 -t $(share)/wayland-sessions session/desktop.desktop
	install -Dm644 -t $(share)/glib-2.0/schemas session/window-buttons.gschema.override
	install -Dm644 -t $(userunit)/wayland-wm@.service.d session/wayland-wm@.service.d/reload.conf
