# The assistant: answers and actions, on the computer or online.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop
data     := $(share)/desktop

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

# Its QML (src/shell, the module qs.assistant) is linted against the shell's
# modules, which qmllint looks up in a folder named qs, as Quickshell does:
# SHELL_QML, the installed shell's, or this tree's, which the root's make lint
# and the development image pass; QML_IMPORTS adds module folders, such as
# Colors's in this tree; FEATURE_QML, the packages of the features it imports,
# qs.dictation and qs.extras, in this tree (the installed ones are in the shell's folder).
SHELL_QML   ?= /usr/share/desktop/shell
QML_IMPORTS ?=
FEATURE_QML ?=
.PHONY: lint
lint: ## Lint this feature's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	for p in $(FEATURE_QML); do ln -sfn $$p/src/shell $$lint/qs/$$(basename $$p); done; \
	ln -sfn $(CURDIR)/src/shell $$lint/qs/assistant; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  src/shell/*.qml src/feature.qml; \
	status=$$?; rm -r $$lint; exit $$status

install: ## Install into DESTDIR
	install -Dm755 -t $(libexec)/assistant src/assistant
	install -Dm644 -t $(libexec)/assistant src/actions.py src/models.py src/skills.py src/web.py src/providers.py src/chatgpt.py
	install -Dm644 -t $(data)/assistant data/models.json
	install -Dm644 -t $(data)/assistant/skills data/skills/*.md
	install -Dm644 -t $(userunit) system/assistant.socket system/assistant.service system/language-model@.socket \
	  system/language-model@.service system/language-model-ready@.service system/llama-server@.service
	install -d $(userunit)/sockets.target.wants
	ln -sf ../assistant.socket $(userunit)/sockets.target.wants/assistant.socket
# What it shows in the shell: its QML, the module qs.assistant, in the shell's
# folder, and what it adds there (packages/shell/src/services/Features.qml).
	install -Dm644 -t $(data)/shell/assistant src/shell/*.qml src/shell/assistant.js src/shell/qmldir
	install -Dm644 src/feature.qml $(data)/shell/features/assistant.qml
	install -Dm644 src/shortcuts.lua $(data)/compositor/shortcuts.d/assistant.lua
