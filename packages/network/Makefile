# Network: joining Wi-Fi networks and VPNs from the shell.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests. The connection agent is Rust (Cargo.toml), built offline
# with Fedora's crates (.cargo/config.toml) into CARGO_TARGET_DIR; its lock is
# made again for the crates there are.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR

.PHONY: help install build lock test test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

install: build ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(CARGO_TARGET_DIR)/release/connection-agent

lock:
	cargo generate-lockfile --offline --quiet

build: lock ## Build the Rust programs
	cargo build --release --offline

test: lock ## Run the Rust programs' unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5
