# The shell: bars, dock, panels, Settings, notifications, and the lock screen.

NAME := shell
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-translations ## Install into DESTDIR
	# Every file of the shell's code, but its tests, beside the code they test.
	cd quickshell && find . -type f ! -name 'tst_*' ! -name 'test_*' ! -path '*/__pycache__/*' \
	  -exec install -Dm644 {} $(data)/shell/{} \;
	# The shell's settings by default (services/preferences/SettingsFile.qml).
	install -Dm644 defaults.json $(data)/shell/defaults.json
# Where extensions' packages put what they add (services/arrangement/Extensions.qml).
	install -d $(data)/shell/extensions
	install -Dm755 command/extensions $(usr)/bin/shapebit-extensions
	$(call install-units,$(userunit),shell.service shell-safe.service)
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../shapebit-shell.service $(userunit)/graphical-session.target.wants/shapebit-shell.service
	# Settings among the applications, named in each language as its window is.
	install -Dm644 settings-entry/settings.desktop $(share)/applications/software.shapebit.Settings.desktop
	install -Dm644 settings-entry/settings.svg $(share)/icons/hicolor/scalable/apps/software.shapebit.Settings.svg
	for po in $(wildcard po/*.po); do l=$$(basename $$po .po); \
	  name=$$(grep -A2 '^msgctxt "SettingsWindow|"$$' $$po | grep -A1 '^msgid "Settings"$$' | sed -n 's/^msgstr "\(.*\)"$$/\1/p'); \
	  test -z "$$name" || echo "Name[$$l]=$$name" >>$(share)/applications/software.shapebit.Settings.desktop; done
