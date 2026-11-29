# Updates: os-update, its timer, who may run it, and which updates it accepts.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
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

# Its QML (src/shell, the module qs.updates) is linted against the shell's
# modules, which qmllint looks up in a folder named qs, as Quickshell does:
# SHELL_QML, the installed shell's, or this tree's, which the root's make lint
# and the development image pass; QML_IMPORTS adds module folders, such as
# Colors's in this tree.
SHELL_QML   ?= /usr/share/desktop/shell
QML_IMPORTS ?=
.PHONY: lint
lint: ## Lint this feature's QML
	lint=$$(mktemp -d); mkdir $$lint/qs; \
	for d in $(SHELL_QML)/*/; do ln -s $$d $$lint/qs/; done; \
	ln -sfn $(CURDIR)/src/shell $$lint/qs/updates; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  src/shell/*.qml src/feature.qml; \
	status=$$?; rm -r $$lint; exit $$status

# The signature policy is the one file in /etc: containers read
# /etc/containers/policy.json instead of containers-common's in /usr, and it has
# no drop-ins (README.md).
install: ## Install into DESTDIR
	install -Dm755 src/os-update $(usr)/libexec/os-update
	install -Dm644 -t $(systemd)/system system/os-update@.service system/os-update.timer
	install -Dm644 system/os-update.preset $(systemd)/system-preset/50-os-update.preset
	install -Dm644 system/os-update.tmpfiles $(usr)/lib/tmpfiles.d/os-update.conf
	install -Dm644 system/os-update.rules $(share)/polkit-1/rules.d/50-os-update.rules
	install -Dm644 data/release-image.pub $(share)/pki/containers/shapebit-os.pub
	install -Dm644 system/shapebit-os.yaml $(share)/containers/registries.d/shapebit-os.yaml
	install -Dm644 system/policy.json $(DESTDIR)/etc/containers/policy.json
# What it shows in the shell: its QML, the module qs.updates, in the shell's
# folder, and what it adds there (packages/shell/src/services/Features.qml).
	install -Dm644 -t $(data)/shell/updates src/shell/*.qml src/shell/qmldir
	install -Dm644 src/feature.qml $(data)/shell/features/updates.qml
