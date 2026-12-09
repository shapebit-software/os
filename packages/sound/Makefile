# Sound: PipeWire, and the microphone's level for the shell.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. The microphone's level is Rust (Cargo.toml), built
# offline (.cargo/config.toml) into CARGO_TARGET_DIR.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
data     := $(share)/desktop
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR
# The program installed: the one built here, or one built already, as
# rpmbuild's (sound.spec).
LEVEL    ?= $(CARGO_TARGET_DIR)/release/microphone-level

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install lock test test-unit test-integration $(CARGO_TARGET_DIR)/release/microphone-level
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

lock:
	cargo generate-lockfile --offline --quiet

$(CARGO_TARGET_DIR)/release/microphone-level: lock
	cargo build --release --offline

test: lock ## Run the microphone level's unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

install: $(LEVEL) ## Install into DESTDIR
# What it shows in the shell: its QML, the module qs.sound, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/sound $(filter-out volume/extension.qml volume/tst_%,$(wildcard volume/*.qml volume/*.js)) volume/qmldir
	install -Dm644 volume/extension.qml $(data)/shell/extensions/sound.qml
	install -Dm755 $(LEVEL) $(usr)/libexec/desktop/microphone-level
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/sound.qm; done
