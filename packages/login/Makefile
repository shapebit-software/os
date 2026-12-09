# Login: the login screen, and the secrets it unlocks.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share

# Its catalogs, installed compiled (packages/language/README.md).
CONVERTED := translations/*.po

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

install: ## Install into DESTDIR
	install -Dm644 compositor.lua $(usr)/lib/sddm/compositor.lua
	install -Dm644 login.conf $(usr)/lib/sddm/sddm.conf.d/10-login.conf
	install -Dm644 -t $(share)/sddm/themes/login theme/*
	# The parts the login screen and the lock screen share.
	install -Dm644 -t $(usr)/lib64/qt6/qml/Greeter $(filter-out Greeter/tst_%,$(wildcard Greeter/*.qml Greeter/*.js)) Greeter/qmldir
	# The theme's words: SDDM loads LANGUAGE.qm from its TranslationsDirectory,
	# in the system's language.
	install -d $(share)/sddm/themes/login/translations
	for po in $(wildcard translations/*.po); do \
	  lrelease-qt6 -silent $$po -qm $(share)/sddm/themes/login/translations/$$(basename $$po .po).qm; done
	install -Dm644 geoclue.tmpfiles $(usr)/lib/tmpfiles.d/geoclue.conf
