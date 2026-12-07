# Portal: what applications ask of the desktop.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. The portal backend is Rust (Cargo.toml), built offline
# with Fedora's crates (.cargo/config.toml) into CARGO_TARGET_DIR; its lock is
# made again for the crates there are.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop
data     := $(share)/desktop
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR
# The portal backend installed: the one built here, or one built already,
# as rpmbuild's (portal.spec).
BACKEND  ?= $(CARGO_TARGET_DIR)/release/portal

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install build lock test test-unit test-integration $(CARGO_TARGET_DIR)/release/portal
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

lock:
	cargo generate-lockfile --offline --quiet

build: $(CARGO_TARGET_DIR)/release/portal ## Build the portal backend
$(CARGO_TARGET_DIR)/release/portal: lock
	cargo build --release --offline

test: lock ## Run the portal backend's unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# Its QML (dialogs, the module qs.portal) is linted against the shell's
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
	ln -sfn $(CURDIR)/dialogs $$lint/qs/portal; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out dialogs/tst_%,$(wildcard dialogs/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

install: $(BACKEND) ## Install into DESTDIR
# What it shows in the shell: its QML, the module qs.portal, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/portal $(filter-out dialogs/extension.qml dialogs/tst_%,$(wildcard dialogs/*.qml)) dialogs/qmldir
	install -Dm644 dialogs/extension.qml $(data)/shell/extensions/portal.qml
	install -Dm755 $(BACKEND) $(libexec)/portal
	install -Dm755 -t $(libexec) screen-sharing/share-picker
	install -Dm644 portals.conf $(share)/xdg-desktop-portal/shapebit-portals.conf
	install -Dm644 backend/shell.portal $(share)/xdg-desktop-portal/portals/shell.portal
	install -Dm644 backend/portal.dbus.service $(share)/dbus-1/services/org.freedesktop.impl.portal.desktop.shell.service
	install -Dm644 portals.environment.conf $(usr)/lib/environment.d/60-portals.conf
# Screen sharing: Hyprland's portal asks the share picker.
	install -Dm644 screen-sharing/xdph.conf $(data)/portal/hypr/xdph.conf
	install -Dm644 screen-sharing/xdph.service.conf $(userunit)/xdg-desktop-portal-hyprland.service.d/10-picker.conf
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/portal.qm; done
	# Its helpers' words in each language, compiled (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(data)/locale/$$l/LC_MESSAGES/portal.mo $$po; done
