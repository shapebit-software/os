# Dictation: speech written into the application in use.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
data     := $(share)/desktop
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

# Its QML (src/shell, the module qs.dictation) is linted against the shell's
# modules, which qmllint looks up in a folder named qs, as Quickshell does:
# SHELL_QML, the installed shell's, or this tree's, which the root's make lint
# and the development image pass; QML_IMPORTS adds module folders, such as
# Colors's in this tree; FEATURE_QML, the packages of the features it imports,
# qs.extras, in this tree (the installed ones are in the shell's folder).
SHELL_QML   ?= /usr/share/desktop/shell
QML_IMPORTS ?=
FEATURE_QML ?=
.PHONY: lint
lint: ## Lint this feature's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(FEATURE_QML); do ln -sfn $$p/src/shell $$lint/qs/$$(basename $$p); done; \
	ln -sfn $(CURDIR)/src/shell $$lint/qs/dictation; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  src/shell/*.qml src/feature.qml; \
	status=$$?; rm -r $$lint; exit $$status

install: ## Install into DESTDIR
	install -Dm755 -t $(libexec) src/dictate src/hear src/dictate-engine
	install -Dm644 src/shortcuts.lua $(data)/compositor/shortcuts.d/dictation.lua
	install -Dm644 -t $(userunit) system/speech-model.socket system/speech-model.service
	install -d $(userunit)/sockets.target.wants
	ln -sf ../speech-model.socket $(userunit)/sockets.target.wants/speech-model.socket
# What it shows in the shell: its QML, the module qs.dictation, in the shell's
# folder, and what it adds there (packages/shell/src/services/Features.qml).
	install -Dm644 -t $(data)/shell/dictation src/shell/*.qml src/shell/qmldir
	install -Dm644 src/feature.qml $(data)/shell/features/dictation.qml
