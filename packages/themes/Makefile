# Themes: the desktop's palette and themes, and the QML module that reads them.

NAME := themes
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

themes := $(data)/themes

.PHONY: values

# The palette and the built-in themes, each as written and resolved, and the
# format, for themes to name in $schema.
install: install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm644 -t $(themes) palette.toml palette.json schema/theme-1.schema.json
	install -Dm644 -t $(themes)/builtin builtin/*.toml builtin/*.json
	install -Dm644 -t $(usr)/lib64/qt6/qml/ShapeBit/Themes qml-library/ShapeBit/Themes/qmldir qml-library/ShapeBit/Themes/Themes.qml qml-library/ShapeBit/Themes/Roles.qml
	install -Dm644 themes.environment.conf $(usr)/lib/environment.d/60-themes.conf
# The person's own themes' importing, with the resolver's checks it uses.
	install -Dm755 importing/theme-import $(libexec)/theme-import
	install -Dm755 schema/resolve.py $(libexec)/themes/resolve.py

values: ## Resolve the palette and the built-in themes into their JSON (palette.json, builtin/*.json)
	python3 schema/resolve.py
