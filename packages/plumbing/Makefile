# Plumbing: what ShapeBit's packages share in their builds: the crate their
# Rust programs build with, installed as a crate of Fedora's registry, where
# those builds find it; and the rules every package's Makefile includes
# (make/package.mk), which this Makefile includes from here.

NAME := plumbing
include make/package.mk

crate := $(usr)/share/cargo/registry/plumbing-$(shell sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml)

# Its source, as a registry keeps a crate: with a checksum file that checks
# nothing, as Fedora's crates have.
install: ## Install into DESTDIR
	install -Dm644 -t $(crate) Cargo.toml
	install -Dm644 -t $(crate)/src src/*.rs
	echo '{"files":{},"package":""}' >$(crate)/.cargo-checksum.json
	install -Dm644 -t $(share)/plumbing make/package.mk
