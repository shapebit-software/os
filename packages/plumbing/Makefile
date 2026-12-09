# Plumbing: what ShapeBit's Rust programs share.
# A plain GNU Makefile: install into DESTDIR under PREFIX, as a crate of
# Fedora's registry, where the programs' builds find it; and run this
# package's own tests. Built offline with Fedora's crates (.cargo/config.toml)
# into CARGO_TARGET_DIR; its lock is made again for the crates there are.

PREFIX   ?= /usr
DESTDIR  ?=
crate    := $(DESTDIR)$(PREFIX)/share/cargo/registry/plumbing-$(shell sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml)
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR

.PHONY: help install lock test test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# Its source, as a registry keeps a crate: with a checksum file that checks
# nothing, as Fedora's crates have.
install: ## Install into DESTDIR
	install -Dm644 -t $(crate) Cargo.toml
	install -Dm644 -t $(crate)/src src/*.rs
	echo '{"files":{},"package":""}' >$(crate)/.cargo-checksum.json

lock:
	cargo generate-lockfile --offline --quiet

test: lock ## Run its unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5
