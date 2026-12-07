# The shell: bars, dock, panels, Settings, notifications, and the lock screen.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd
userunit := $(systemd)/user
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

# The shell's folders import each other as qs.<folder>, which qmllint looks up
# in a directory named qs. Themes is the installed module, in Qt's folder of
# modules; QML_IMPORTS adds module folders, such as Themes's in this tree,
# which the root's make lint and the development image pass.
QML_IMPORTS ?=
.PHONY: lint
lint: ## Lint the shell
	lint=$$(mktemp -d); ln -s $(CURDIR)/quickshell $$lint/qs; \
	qmllint-qt6 --max-warnings 0 --uncreatable-type disable -I $$lint $(addprefix -I ,$(QML_IMPORTS)) \
	  $(filter-out %/tst_%,$(wildcard quickshell/*.qml quickshell/*/*.qml quickshell/*/*/*.qml)); \
	status=$$?; rm -r $$lint; exit $$status

install: ## Install into DESTDIR
	# Every file of the shell's code, but its tests, beside the code they test.
	cd quickshell && find . -type f ! -name 'tst_*' ! -name 'test_*' ! -path '*/__pycache__/*' \
	  -exec install -Dm644 {} $(data)/shell/{} \;
	# The shell's settings by default (services/preferences/SettingsFile.qml).
	install -Dm644 defaults.json $(data)/shell/defaults.json
# Where extensions' packages put what they add (services/arrangement/Extensions.qml).
	install -d $(data)/shell/extensions
	install -Dm755 -t $(usr)/bin command/desktop-extensions
	install -Dm644 -t $(userunit) shell.service shell-safe.service
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../shell.service $(userunit)/graphical-session.target.wants/shell.service
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/shell.qm; done
	# Settings among the applications, named in each language as its window is.
	install -Dm644 settings.desktop $(share)/applications/settings.desktop
	install -Dm644 settings.svg $(share)/icons/hicolor/scalable/apps/settings.svg
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  name=$$(grep -A2 '^msgctxt "SettingsWindow|"$$' $$po | grep -A1 '^msgid "Settings"$$' | sed -n 's/^msgstr "\(.*\)"$$/\1/p'); \
	  test -z "$$name" || echo "Name[$$l]=$$name" >>$(share)/applications/settings.desktop; done
