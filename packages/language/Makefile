# Language: the shell in the person's language (the QML module Translations),
# and its settings (shell, the extension qs.language).
# A plain GNU Makefile: build the module with CMake, install into DESTDIR
# under PREFIX, and run this package's own tests.

PREFIX  ?= /usr
DESTDIR ?=
usr     := $(DESTDIR)$(PREFIX)
qml     := $(usr)/lib64/qt6/qml/Translations
shell   := $(usr)/share/desktop/shell
# Python's own folder of modules, as the spec's %{python3_sitelib}.
python  := $(DESTDIR)$(shell python3 -c 'import sysconfig; print(sysconfig.get_path("purelib", vars={"base": "$(PREFIX)"}))')
BUILD   ?= build
# The module's sources, installed as the plugin they build, and its catalogs,
# installed compiled (conformance).
CONVERTED := Translations/translations.cpp Translations/translations.hpp translations/*.po

.PHONY: help build install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

build: ## Build the module into BUILD/Translations
	cmake -S Translations -B $(BUILD) -DCMAKE_BUILD_TYPE=RelWithDebInfo
	cmake --build $(BUILD)

install: build ## Install into DESTDIR
	install -Dm755 $(BUILD)/Translations/libtranslations.so $(qml)/libtranslations.so
	install -Dm644 -t $(qml) $(BUILD)/Translations/qmldir $(BUILD)/Translations/translations.qmltypes
	install -d $(usr)/share/desktop/translations
# The helpers' module of their translations, and the folder of their catalogs.
	install -Dm644 -t $(python) helpers/desktop_translations.py
	install -d $(usr)/share/desktop/locale
# What it shows in the shell: its QML, the module qs.language, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(shell)/language $(filter-out shell/extension.qml shell/tst_%,$(wildcard shell/*.qml shell/*.js)) \
	  shell/qmldir shell/defaults.json
	install -Dm644 shell/extension.qml $(shell)/extensions/language.qml
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(usr)/share/desktop/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(usr)/share/desktop/translations/$$l/language.qm; done

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

