# Speech: what is said, written down, for dictation, the assistant, and captions.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. The programs are Rust (Cargo.toml), built offline with
# Fedora's crates (.cargo/config.toml) into CARGO_TARGET_DIR; their lock is
# made again for the crates there are. speech-engine needs sherpa-onnx's
# development files; the tests build it with made-up models (fake-engine).

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
userunit := $(usr)/lib/systemd/user
# The desktop's programs, apart from the system's.
libexec  := $(usr)/libexec/desktop

CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR
# What the engine's build reads the C APIs of sherpa-onnx and ONNX Runtime through (engine/build.rs).
BUILD_ONLY := engine/models.h
# The programs installed: those built here, or built already, as rpmbuild's
# (speech.spec).
PROGRAMS ?= $(CARGO_TARGET_DIR)/release

.PHONY: help install programs hear engine fake-engine lock test test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

lock:
	cargo generate-lockfile --offline --quiet

programs: hear engine ## Build the programs

hear: lock ## Build hear
	cargo build --release --offline --bin hear

engine: lock ## Build speech-engine
	cargo build --release --offline --features sherpa --bin speech-engine

fake-engine: lock ## Build speech-engine with made-up models, for the tests
	cargo build --release --offline --features fake --bin speech-engine --target-dir $(CARGO_TARGET_DIR)/fake

test: lock ## Run the programs' unit tests
	cargo test --offline --features fake --target-dir $(CARGO_TARGET_DIR)/fake

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

install: $(if $(filter $(CARGO_TARGET_DIR)/release,$(PROGRAMS)),programs) ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(PROGRAMS)/hear $(PROGRAMS)/speech-engine
	install -Dm644 -t $(userunit) engine/speech-model.socket engine/speech-model.service
	install -d $(userunit)/sockets.target.wants
	ln -sf ../speech-model.socket $(userunit)/sockets.target.wants/speech-model.socket
