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
	install -Dm755 -t $(libexec) flatpak/app-install flatpak/app-catalog flatpak/app-remove
# What it shows in the shell: its QML, the module qs.apps, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/apps $(filter-out app-center/extension.qml app-center/tst_%,$(wildcard app-center/*.qml app-center/*.js)) app-center/qmldir
	install -Dm644 app-center/extension.qml $(data)/shell/extensions/apps.qml
	install -Dm644 -t $(data)/browsers fedora.filter
	install -Dm644 -t $(userunit) flatpak/app-update.service flatpak/app-update.timer
	install -d $(userunit)/timers.target.wants
	ln -sf ../app-update.timer $(userunit)/timers.target.wants/app-update.timer
	install -Dm644 flatpak/flathub.flatpakrepo $(share)/flatpak/remotes.d/flathub.flatpakrepo
	install -Dm644 shapebit-mimeapps.list $(share)/applications/shapebit-mimeapps.list
	# New Distrobox containers start from Fedora's toolbox image of this Fedora
	# version, rather than its latest.
	install -d $(share)/distrobox
	echo 'container_image_default="registry.fedoraproject.org/fedora-toolbox:$(or $(FEDORA),$(error FEDORA is not set))"' \
	  >$(share)/distrobox/distrobox.conf
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/apps.qm; done
	# Its helpers' words in each language, compiled (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(data)/locale/$$l/LC_MESSAGES/apps.mo $$po; done
