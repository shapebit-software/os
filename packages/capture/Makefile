# Capture: screenshots, screen and voice recordings, and the camera.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop
data     := $(share)/desktop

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
	install -Dm755 -t $(libexec) camera/camera silence/skip-silence
# What it shows in the shell: its QML, the module qs.capture, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/capture $(filter-out overlay/extension.qml overlay/tst_%,$(wildcard overlay/*.qml)) overlay/*.js overlay/qmldir
	install -Dm644 overlay/extension.qml $(data)/shell/extensions/capture.qml
	install -Dm644 defaults.json $(data)/shell/capture/defaults.json
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/capture.lua
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/capture.qm; done
