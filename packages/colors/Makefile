# Colors: the system's colors, and the QML module made from them.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests and generator.

PREFIX  ?= /usr
DESTDIR ?=
datadir := $(DESTDIR)$(PREFIX)/share
qmldir  := $(DESTDIR)$(PREFIX)/lib64/qt6/qml

.PHONY: help install values test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

install: ## Install into DESTDIR
	install -Dm644 data/colors.toml $(datadir)/colors/colors.toml
	install -Dm644 -t $(qmldir)/Colors src/Colors/*

values: ## Write the QML module's values (src/Colors/ColorValues.qml) from data/colors.toml
	python3 tools/colors.py

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5
