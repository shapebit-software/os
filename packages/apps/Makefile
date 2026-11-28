# Apps: Flathub, the built-in apps, and installing and updating apps.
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

# Its QML (src/shell, the module qs.apps) is linted against the shell's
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
	ln -sfn $(CURDIR)/src/shell $$lint/qs/apps; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  src/shell/*.qml src/feature.qml; \
	status=$$?; rm -r $$lint; exit $$status

install: ## Install into DESTDIR
	install -Dm755 -t $(libexec) src/app-install src/app-catalog src/app-remove
# What it shows in the shell: its QML, the module qs.apps, in the shell's
# folder, and what it adds there (packages/shell/src/services/Features.qml).
	install -Dm644 -t $(data)/shell/apps src/shell/*.qml src/shell/qmldir
	install -Dm644 src/feature.qml $(data)/shell/features/apps.qml
	install -Dm644 -t $(data)/browsers data/fedora.filter
	install -Dm644 -t $(userunit) system/app-update.service system/app-update.timer
	install -d $(userunit)/timers.target.wants
	ln -sf ../app-update.timer $(userunit)/timers.target.wants/app-update.timer
	install -Dm644 system/flathub.flatpakrepo $(share)/flatpak/remotes.d/flathub.flatpakrepo
	install -Dm644 system/shapebit-mimeapps.list $(share)/applications/shapebit-mimeapps.list
	# New Distrobox containers start from Fedora's toolbox image of this Fedora
	# version, rather than its latest.
	install -d $(share)/distrobox
	echo 'container_image_default="registry.fedoraproject.org/fedora-toolbox:$(or $(FEDORA),$(error FEDORA is not set))"' \
	  >$(share)/distrobox/distrobox.conf
