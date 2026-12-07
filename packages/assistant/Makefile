# The assistant: answers and actions, on the computer or online.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. The service is Rust (Cargo.toml), built offline with
# Fedora's crates (.cargo/config.toml) into CARGO_TARGET_DIR, with
# CARGO_FEATURES, such as online for its tests' providers; its lock is made
# again for the crates there are.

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
CARGO_FEATURES ?=
# The service installed: the one built here, or one built already, as
# rpmbuild's (assistant.spec).
SERVICE  ?= $(CARGO_TARGET_DIR)/release/assistant

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install build lock test test-unit test-integration $(CARGO_TARGET_DIR)/release/assistant
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

lock:
	cargo generate-lockfile --offline --quiet

build: $(CARGO_TARGET_DIR)/release/assistant ## Build the service
$(CARGO_TARGET_DIR)/release/assistant: lock
	cargo build --release --offline $(if $(CARGO_FEATURES),--features $(CARGO_FEATURES))

test: lock ## Run the service's unit tests
	cargo test --offline
	cargo test --offline --features online

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# Its QML (conversation, the module qs.assistant) is linted against the shell's
# modules, which qmllint looks up in a folder named qs, as Quickshell does:
# SHELL_QML, the installed shell's, or this tree's, which the root's make lint
# and the development image pass; QML_IMPORTS adds module folders, such as
# Themes's in this tree; EXTENSION_QML, the packages of the extensions it imports,
# qs.dictation and qs.extras, in this tree (the installed ones are in the shell's folder).
SHELL_QML   ?= /usr/share/desktop/shell
QML_IMPORTS ?=
EXTENSION_QML ?=
.PHONY: lint
lint: ## Lint this package's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(EXTENSION_QML); do ln -sfn $$p $$lint/qs/$$(sed -n 's/^module qs[.]//p' $$p/qmldir); done; \
	ln -sfn $(CURDIR)/conversation $$lint/qs/assistant; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out conversation/tst_%,$(wildcard conversation/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

install: $(SERVICE) ## Install into DESTDIR
	install -Dm755 $(SERVICE) $(libexec)/assistant
	install -Dm644 -t $(data)/assistant inference/models.json
	install -Dm644 -t $(data)/assistant/skills $(wildcard skills/*.md)
	install -Dm644 -t $(userunit) daemon/assistant.socket daemon/assistant.service inference/language-model@.socket \
	  inference/language-model@.service inference/language-model-ready@.service inference/llama-server@.service
	install -d $(userunit)/sockets.target.wants
	ln -sf ../assistant.socket $(userunit)/sockets.target.wants/assistant.socket
# What it shows in the shell: its QML, the module qs.assistant, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/assistant $(filter-out conversation/extension.qml conversation/tst_%,$(wildcard conversation/*.qml)) conversation/assistant.js conversation/qmldir
	install -Dm644 conversation/extension.qml $(data)/shell/extensions/assistant.qml
	install -Dm644 defaults.json $(data)/shell/assistant/defaults.json
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/assistant.lua
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/assistant.qm; done
	# Its helpers' words in each language, compiled (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(data)/locale/$$l/LC_MESSAGES/assistant.mo $$po; done
