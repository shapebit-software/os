# The wallpaper: the pictures and gradients, the QML module that draws them,
# each person's choice where the login screen reads it, and the shell's
# extension that chooses it. A plain GNU Makefile: install into DESTDIR under
# PREFIX, and run this package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
data     := $(share)/desktop
qmldir   := $(usr)/lib64/qt6/qml
libexec  := $(usr)/libexec/desktop

BUILD_ONLY := pictures/build.py backgrounds/LICENSE
# The pictures, the originals, which the system has as JPEGs: one wallpaper
# each, or in a folder, an adaptive wallpaper's; and its catalogs, installed
# compiled (packages/language/README.md).
CONVERTED := backgrounds/*.png backgrounds/*.jpg backgrounds/*.jpeg backgrounds/*/*.png backgrounds/*/*.jpg backgrounds/*/*.jpeg backgrounds/*/wallpaper.json \
  translations/*.po

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# The pictures as JPEGs, from the originals here, their previews, how light
# each is along its edges, and the index (pictures/build.py), built into
# build/ once, and again only when an original or the build changes: it takes
# most of a minute, which every install, such as make sync's, would wait for.
# A new build replaces the old whole, so a stopped or a second build leaves
# none half done.
built    := build/backgrounds
# Only what the build reads, as CONVERTED names it: another file, such as one
# whose name has a space, which Make cannot name, is not the build's.
originals := $(wildcard $(filter backgrounds/%,$(CONVERTED)))

$(built)/backgrounds.json: $(originals) pictures/build.py manifest/manifest.py
	rm -rf $(built).new
	python3 pictures/build.py backgrounds $(built).new
	rm -rf $(built)
	mv $(built).new $(built)

install: $(built)/backgrounds.json ## Install into DESTDIR
# The pictures, as built; and the module that draws them, in Qt's own folder,
# for the shell, the login screen, and the installer.
	install -d $(data)/backgrounds
	cp -R $(built)/. $(data)/backgrounds/
	install -Dm644 -t $(qmldir)/Wallpaper $(filter-out Wallpaper/tst_%,$(wildcard Wallpaper/*.qml Wallpaper/*.js)) Wallpaper/qmldir
# The person's own wallpapers' importing, with the manifests' checks it
# shares with the build (manifest/), in its own folder.
	install -Dm755 importing/wallpaper-import $(libexec)/wallpaper-import
	install -Dm644 -t $(libexec)/wallpaper manifest/manifest.py manifest/wallpaper-1.schema.json
# Each person's folder, made theirs at their sign-in.
	install -Dm755 choices/wallpaper-folder $(libexec)/wallpaper-folder
	install -Dm644 choices/user-runtime-dir.conf $(usr)/lib/systemd/system/user-runtime-dir@.service.d/wallpaper.conf
	install -Dm644 choices/wallpaper.tmpfiles $(usr)/lib/tmpfiles.d/wallpaper.conf
# What it shows in the shell: its QML, the module qs.wallpaper, in the shell's
# folder, and what it adds there (packages/shell/quickshell/services/arrangement/Extension.qml).
	install -Dm644 -t $(data)/shell/wallpaper $(filter-out shell/extension.qml shell/tst_%,$(wildcard shell/*.qml)) shell/qmldir
	install -Dm644 shell/extension.qml $(data)/shell/extensions/wallpaper.qml
	install -Dm644 shell/defaults.json $(data)/shell/wallpaper/defaults.json
	# Its words in each language, compiled, drafts included
	# (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/translations/$$l; \
	  lrelease-qt6 -silent $$po -qm $(data)/translations/$$l/wallpaper.qm; done
	# Its helpers' words in each language, compiled (packages/language/README.md).
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(data)/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(data)/locale/$$l/LC_MESSAGES/wallpaper.mo $$po; done
