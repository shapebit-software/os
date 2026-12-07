# User extensions: the person's own extensions, apart from the shell.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. The host is Rust (Cargo.toml), built offline with
# Fedora's crates (.cargo/config.toml) into CARGO_TARGET_DIR; its lock is made
# again for the crates there are.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
libexec  := $(usr)/libexec/desktop
data     := $(share)/desktop
userunit := $(usr)/lib/systemd/user
# Python's own folder of modules, as the spec's %{python3_sitelib}.
python   := $(DESTDIR)$(shell python3 -c 'import sysconfig; print(sysconfig.get_path("purelib", vars={"base": "$(PREFIX)"}))')
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install build lock test test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

lock:
	cargo generate-lockfile --offline --quiet

build: lock ## Build the host
	cargo build --release --offline

test: lock ## Run the host's unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# Its QML (bridge, the module qs.userextensions) is linted against the shell's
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
	ln -sfn $(CURDIR)/bridge $$lint/qs/userextensions; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out bridge/tst_%,$(wildcard bridge/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

install: build ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(CARGO_TARGET_DIR)/release/extension-host
	install -Dm644 -t $(userunit) extension-host.service
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../extension-host.service $(userunit)/graphical-session.target.wants/extension-host.service
# What it shows in the shell: its QML, the module qs.userextensions, in the
# shell's folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/userextensions $(filter-out bridge/extension.qml bridge/tst_%,$(wildcard bridge/*.qml bridge/*.js)) bridge/qmldir
	install -Dm644 bridge/extension.qml $(data)/shell/extensions/user-extensions.qml
# For those who write one: the helper, and an example to start from
# (desktop-extensions dev /usr/share/desktop/extension-example).
	install -Dm644 -t $(python) sdk/desktop_extension.py
	install -Dm644 -t $(data)/extension-example example/manifest.json
	install -Dm755 -t $(data)/extension-example example/counter.py
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/user-extensions.qm; done
