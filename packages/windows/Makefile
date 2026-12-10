# Windows: the compositor, its layouts, workspaces, and shortcuts.

NAME := windows
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

.PHONY: validate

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

install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm644 -t $(data)/compositor compositor/hyprland.lua compositor/layouts.lua compositor/shortcuts.lua compositor/workspaces.lua
	# Where extensions' packages put their shortcuts (shortcuts.lua, shortcuts.load).
	install -d $(data)/compositor/shortcuts.d
	install -Dm644 session/desktop.desktop $(share)/wayland-sessions/shapebit.desktop
	install -Dm644 -t $(share)/glib-2.0/schemas session/window-buttons.gschema.override
	install -Dm644 -t $(userunit)/wayland-wm@.service.d session/wayland-wm@.service.d/reload.conf
