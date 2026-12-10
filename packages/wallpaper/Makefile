# The wallpaper: the pictures and gradients, the QML module that draws them,
# each person's choice where the login screen reads it, and the shell's
# extension that chooses it.

NAME := wallpaper
BUILD_ONLY := pictures/build.py backgrounds/LICENSE
# The pictures, the originals, which the system has as JPEGs: one wallpaper
# each, or in a folder, an adaptive wallpaper's.
CONVERTED := backgrounds/*.png backgrounds/*.jpg backgrounds/*.jpeg backgrounds/*/*.png backgrounds/*/*.jpg backgrounds/*/*.jpeg backgrounds/*/wallpaper.json
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

qmldir := $(usr)/lib64/qt6/qml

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

$(built)/backgrounds.json: $(originals) pictures/build.py schema/manifest.py
	rm -rf $(built).new
	python3 pictures/build.py backgrounds $(built).new
	rm -rf $(built)
	mv $(built).new $(built)

install: $(built)/backgrounds.json install-shell-extension install-translations install-gettext ## Install into DESTDIR
# The pictures, as built; and the module that draws them, in Qt's own folder,
# for the shell, the login screen, and the installer.
	install -d $(data)/backgrounds
	cp -R $(built)/. $(data)/backgrounds/
	install -Dm644 -t $(qmldir)/ShapeBit/Wallpaper $(filter-out qml-library/ShapeBit/Wallpaper/tst_%,$(wildcard qml-library/ShapeBit/Wallpaper/*.qml qml-library/ShapeBit/Wallpaper/*.js)) qml-library/ShapeBit/Wallpaper/qmldir
# The person's own wallpapers' importing, with the manifests' checks it
# shares with the build (schema/), in its own folder.
	install -Dm755 importing/wallpaper-import $(libexec)/wallpaper-import
	install -Dm644 -t $(libexec)/wallpaper schema/manifest.py schema/wallpaper-1.schema.json
# Each person's folder, made theirs at their sign-in.
	install -Dm755 choices/wallpaper-folder $(libexec)/wallpaper-folder
	install -Dm644 choices/user-runtime-dir.conf $(systemd)/system/user-runtime-dir@.service.d/wallpaper.conf
	install -Dm644 choices/wallpaper.tmpfiles $(usr)/lib/tmpfiles.d/shapebit-wallpaper.conf
