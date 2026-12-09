# Dictation: speech written into the application in use.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. Its program, dictate, is Rust (Cargo.toml), built
# offline with Fedora's crates (.cargo/config.toml) into CARGO_TARGET_DIR; its
# lock is made again for the crates there are.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
data     := $(share)/desktop
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop

CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR
# The program installed: the one built here, or one built already, as
# rpmbuild's (dictation.spec).
PROGRAM  ?= $(CARGO_TARGET_DIR)/release/dictate

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install program lock test test-unit test-integration $(CARGO_TARGET_DIR)/release/dictate
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

lock:
	cargo generate-lockfile --offline --quiet

program: $(CARGO_TARGET_DIR)/release/dictate ## Build dictate
$(CARGO_TARGET_DIR)/release/dictate: lock
	cargo build --release --offline

test: lock ## Run dictate's unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

install: $(PROGRAM) ## Install into DESTDIR
	install -Dm755 $(PROGRAM) $(libexec)/dictate
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/dictation.lua
# What it shows in the shell: its QML, the module qs.dictation, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/dictation $(filter-out overlay/extension.qml overlay/tst_%,$(wildcard overlay/*.qml)) overlay/qmldir
	install -Dm644 overlay/extension.qml $(data)/shell/extensions/dictation.qml
	install -Dm644 defaults.json $(data)/shell/dictation/defaults.json
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/dictation.qm; done
