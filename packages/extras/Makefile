# Extras: what is too large for the OS image, such as speech and language models.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
# The desktop's programs and data, apart from the system's.
libexec  := $(usr)/libexec/desktop
data     := $(share)/desktop
# Others' license texts, which the License tag does not name.
NOTICES  := model-licenses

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
	install -Dm755 -t $(libexec) extra/extra
	install -Dm644 -t $(data) extra/extras.json
# What it shows in the shell: its QML, the module qs.extras, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extensions.qml).
	install -Dm644 -t $(data)/shell/extras $(filter-out offers/extension.qml offers/tst_%,$(wildcard offers/*.qml)) offers/qmldir
	install -Dm644 offers/extension.qml $(data)/shell/extensions/extras.qml
	install -Dm644 extra/extras.tmpfiles $(usr)/lib/tmpfiles.d/extras.conf
	install -d $(share)/licenses && cp -r model-licenses/. $(share)/licenses/
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/extras.qm; done
	# Its helpers' words in each language, compiled (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(data)/locale/$$l/LC_MESSAGES/extras.mo $$po; done
