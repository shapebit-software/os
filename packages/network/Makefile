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
data     := $(usr)/share/desktop
systemd  := $(usr)/lib/systemd
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install build lock test test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

install: build ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(CARGO_TARGET_DIR)/release/connection-agent
# What protects the computer on a network it does not trust: the firewall,
# no answering for its name, and authenticated time (protection).
	install -Dm644 -t $(usr)/share/network protection/firewall.nft protection/chrony.conf
	install -Dm644 -t $(systemd)/system protection/firewall.service protection/firewall-ssh.service
	install -Dm644 protection/firewall.preset $(systemd)/system-preset/50-firewall.preset
	install -Dm644 protection/resolved.conf $(systemd)/resolved.conf.d/10-no-answers.conf
	install -Dm644 protection/chronyd.conf $(systemd)/system/chronyd.service.d/10-nts.conf
# What it shows in the shell: its QML, the module qs.network, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/network $(filter-out connections/extension.qml connections/tst_%,$(wildcard connections/*.qml)) connections/qmldir
	install -Dm644 connections/extension.qml $(data)/shell/extensions/network.qml
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/network.qm; done

lock:
	cargo generate-lockfile --offline --quiet

build: lock ## Build the Rust programs
	cargo build --release --offline

test: lock ## Run the Rust programs' unit tests
	cargo test --offline

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5
