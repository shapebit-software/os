# Login: the login screen, and the secrets it unlocks.

NAME := login
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: ## Install into DESTDIR
	install -Dm644 session/compositor.lua $(usr)/lib/sddm/compositor.lua
	install -Dm644 session/login.conf $(usr)/lib/sddm/sddm.conf.d/10-login.conf
	install -Dm644 -t $(share)/sddm/themes/shapebit theme/*
	# The parts the login screen and the lock screen share.
	install -Dm644 -t $(usr)/lib64/qt6/qml/ShapeBit/Greeter $(filter-out qml-library/ShapeBit/Greeter/tst_%,$(wildcard qml-library/ShapeBit/Greeter/*.qml qml-library/ShapeBit/Greeter/*.js)) qml-library/ShapeBit/Greeter/qmldir
	# The theme's words: SDDM loads LANGUAGE.qm from its TranslationsDirectory,
	# in the system's language.
	install -d $(share)/sddm/themes/shapebit/translations
	for po in $(wildcard po/*.po); do \
	  lrelease-qt6 -silent $$po -qm $(share)/sddm/themes/shapebit/translations/$$(basename $$po .po).qm; done
	install -Dm644 session/geoclue.tmpfiles $(usr)/lib/tmpfiles.d/shapebit-geoclue.conf
