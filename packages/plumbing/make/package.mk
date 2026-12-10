# What every ShapeBit package's Makefile does alike (packages/README.md).
# A package's Makefile names the package, NAME, and the paths it declares
# (BUILD_ONLY, CONVERTED, NOTICES), then includes this file, from PLUMBING or
# where shapebit-plumbing-make installs it, which its spec BuildRequires; its
# `install` names what it does of these and adds its own lines:
#
#   install-shell-extension its shell extension, shell-extension/
#   install-translations  its catalogs, po/, for the shell (Qt)
#   install-gettext       the same catalogs, for its helpers (gettext)
#   build, lock, test     its Rust programs, when it has a Cargo.toml
#   $(call install-units,FOLDER,FILES)  its systemd units, each as shapebit-NAME
#
# Each install goes into DESTDIR under PREFIX, as rpm's %make_install does.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/shapebit
data     := $(share)/shapebit
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
# Python's own folder of modules, as a spec's %{python3_sitelib}; asked of
# Python only where a package installs a module there.
python    = $(DESTDIR)$(shell python3 -c 'import sysconfig; print(sysconfig.get_path("purelib", vars={"base": "$(PREFIX)"}))')

# Its systemd units into FOLDER, each named as installed: shapebit- and the
# source file's name (AGENTS.md; tools/dev/tests/test_unit_names.py).
install-units = for unit in $(2); do install -Dm644 $$unit $(1)/shapebit-$$(basename $$unit); done

NAME ?= $(error NAME is not set: the package's name, before plumbing's package.mk)

.PHONY: help install install-shell-extension install-translations install-gettext test-unit test-integration
.DEFAULT_GOAL := help

# The Rust targets only with a Cargo.toml, as they are made only then.
help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/' \
	  $(if $(wildcard Cargo.toml),,| grep -vE '^(build|test)[[:space:]]')

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# Its shell extension (packages/shell/README.md): every file of shell-extension/
# but its tests, as shell-extension/ has them, its folders too, which its qmldir lists, as the
# module qs.NAME in the shell's folder, with its settings by default
# (defaults.json); and extension.qml, which says what it adds to the shell
# (packages/shell/quickshell/services/arrangement/Extension.qml). The module's
# folder is NAME's, unless SHELL_MODULE names another.
SHELL_MODULE ?= $(NAME)
install-shell-extension:
	cd shell-extension && find . -type f ! -name 'tst_*' ! -name 'test_*' ! -name extension.qml ! -path '*/__pycache__/*' \
	  -exec install -Dm644 {} $(data)/shell/$(SHELL_MODULE)/{} \;
	install -Dm644 shell-extension/extension.qml $(data)/shell/extensions/$(NAME).qml

# Its words in each language, compiled, drafts included
# (packages/language/README.md): for the shell, as Qt's NAME.qm, and for its
# helpers, as gettext's shapebit-NAME.mo in the system's locale folder, the
# domain named as the package's RPM, which the spec's %find_lang finds.
CONVERTED += $(if $(wildcard po/*.po),po/*.po)
install-translations:
	for po in $(wildcard po/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/$(NAME).qm; done

install-gettext:
	for po in $(wildcard po/*.po); do l=$$(basename $$po .po); \
	  install -d $(share)/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(share)/locale/$$l/LC_MESSAGES/shapebit-$(NAME).mo $$po; done

# Its Rust programs (Cargo.toml), built offline with Fedora's crates
# (.cargo/config.toml) into CARGO_TARGET_DIR, with CARGO_FLAGS, such as the
# features the package's spec builds with, and tested with CARGO_TEST_FLAGS,
# the same unless the package says otherwise; the lock is made again for the
# crates there are. Those installed are in PROGRAMS: those built here, or
# built already, as rpm's %cargo_build leaves them, PROGRAMS=target/rpm; an
# install that names $(built) builds them only in the first case.
ifneq ($(wildcard Cargo.toml),)
CARGO_TARGET_DIR ?= target
export CARGO_TARGET_DIR
CARGO_FLAGS ?=
CARGO_TEST_FLAGS ?= $(CARGO_FLAGS)
PROGRAMS ?= $(CARGO_TARGET_DIR)/release
built := $(if $(filter $(CARGO_TARGET_DIR)/release,$(PROGRAMS)),build)

.PHONY: build lock test

lock:
	cargo generate-lockfile --offline --quiet

build: lock ## Build the Rust programs
	cargo build --release --offline $(CARGO_FLAGS)

test: lock ## Run the Rust programs' unit tests
	cargo test --offline $(CARGO_TEST_FLAGS)
endif
