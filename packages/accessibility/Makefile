# Accessibility: the screen reader, zoom, filters, the keyboard's and the
# pointer's aids, the on-screen keyboard, and live captions. A plain GNU
# Makefile: build the compositor's plugin, install into DESTDIR under PREFIX,
# and run this package's own tests. The plugin (keys/) is built against the
# Hyprland the image has, whose headers hyprland-devel holds. The on-screen
# keyboard's helper is Rust (Cargo.toml), built offline with Fedora's crates
# (.cargo/config.toml) into CARGO_TARGET_DIR; its lock is made again for the
# crates there are.

PREFIX   ?= /usr
DESTDIR  ?=
LIBDIR   ?= $(PREFIX)/lib64
usr      := $(DESTDIR)$(PREFIX)
data     := $(usr)/share/desktop
userunit := $(usr)/lib/systemd/user
CXX      ?= g++
CXXFLAGS ?= -O2 -g
PLUGIN_DEPS := hyprland pixman-1 libdrm sdbus-c++ xkbcommon
# The plugin's sources, installed as the plugin they build (conformance).
BUILD_ONLY := keys/plugin.cpp keys/monitor.cpp keys/aids.cpp keys/monitor.hpp keys/aids.hpp

CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR
# The helper installed: the one built here, or one built already, as
# rpmbuild's (accessibility.spec).
HELPER   ?= $(CARGO_TARGET_DIR)/release/on-screen-keyboard

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help build plugin helper lock test install test-unit test-integration $(CARGO_TARGET_DIR)/release/on-screen-keyboard
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# Always built anew: the source archive gives every file the same time, so
# make could not tell a plugin left in the folder from a new one.
build: plugin helper ## Build the compositor's plugin and the keyboard's helper

plugin:
	$(CXX) -std=c++23 -shared -fPIC $(CXXFLAGS) $(shell pkg-config --cflags $(PLUGIN_DEPS)) \
	  -o keys/accessibility.so keys/plugin.cpp keys/monitor.cpp keys/aids.cpp $(shell pkg-config --libs sdbus-c++) $(LDFLAGS)

lock:
	cargo generate-lockfile --offline --quiet

helper: $(CARGO_TARGET_DIR)/release/on-screen-keyboard
$(CARGO_TARGET_DIR)/release/on-screen-keyboard: lock
	cargo build --release --offline

test: lock ## Run the helper's unit tests
	cargo test --offline

install: plugin $(HELPER) ## Install into DESTDIR
	install -Dm755 keys/accessibility.so $(DESTDIR)$(LIBDIR)/desktop/accessibility.so
	install -Dm644 -t $(data)/accessibility/filters filters/*.frag
	install -Dm644 compositor.lua $(data)/compositor/shortcuts.d/accessibility.lua
	install -Dm644 login.lua $(data)/accessibility/login.lua
	install -Dm644 -t $(userunit) screen-reader.service
# What it shows in the shell: its QML, the module qs.accessibility, in the
# shell's folder, its settings by default, and what it adds there
# (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/accessibility $(filter-out shell/extension.qml shell/tst_%,$(wildcard shell/*.qml shell/*.js)) shell/qmldir
	install -Dm644 defaults.json $(data)/shell/accessibility/defaults.json
	install -Dm644 shell/extension.qml $(data)/shell/extensions/accessibility.qml
	install -Dm755 $(HELPER) $(usr)/libexec/desktop/on-screen-keyboard
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/accessibility.qm; done

# Its QML (shell, the module qs.accessibility) is linted against the shell's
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
	ln -sfn $(CURDIR)/shell $$lint/qs/accessibility; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out shell/tst_%,$(wildcard shell/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5
