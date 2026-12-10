# Language: the shell in the person's language (the QML module ShapeBit.Translations),
# and its settings (shell, the extension qs.language). The module builds with
# CMake.

NAME := language
# The module's sources, installed as the plugin they build (conformance).
CONVERTED := qml-library/ShapeBit/Translations/translations.cpp qml-library/ShapeBit/Translations/translations.hpp
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

qml   := $(usr)/lib64/qt6/qml/ShapeBit/Translations
BUILD ?= build

.PHONY: build

build: ## Build the module into BUILD/ShapeBit/Translations
	cmake -S qml-library/ShapeBit/Translations -B $(BUILD) -DCMAKE_BUILD_TYPE=RelWithDebInfo
	cmake --build $(BUILD)

install: build install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 $(BUILD)/ShapeBit/Translations/libtranslations.so $(qml)/libtranslations.so
	install -Dm644 -t $(qml) $(BUILD)/ShapeBit/Translations/qmldir $(BUILD)/ShapeBit/Translations/translations.qmltypes
	install -d $(data)/translations
# The helpers' module of their translations.
	install -Dm644 helpers/translations.py $(python)/shapebit/translations.py
