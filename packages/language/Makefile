# Language: the shell in the person's language (the QML module Translations),
# and its settings (shell, the extension qs.language). The module builds with
# CMake.

NAME := language
# The module's sources, installed as the plugin they build (conformance).
CONVERTED := Translations/translations.cpp Translations/translations.hpp
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

qml   := $(usr)/lib64/qt6/qml/Translations
BUILD ?= build

.PHONY: build

build: ## Build the module into BUILD/Translations
	cmake -S Translations -B $(BUILD) -DCMAKE_BUILD_TYPE=RelWithDebInfo
	cmake --build $(BUILD)

install: build install-shell install-translations ## Install into DESTDIR
	install -Dm755 $(BUILD)/Translations/libtranslations.so $(qml)/libtranslations.so
	install -Dm644 -t $(qml) $(BUILD)/Translations/qmldir $(BUILD)/Translations/translations.qmltypes
	install -d $(data)/translations
# The helpers' module of their translations, and the folder of their catalogs.
	install -Dm644 -t $(python) helpers/desktop_translations.py
	install -d $(data)/locale
