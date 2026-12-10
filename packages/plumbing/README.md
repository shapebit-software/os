# Plumbing

What ShapeBit's packages share in their builds; nothing of it is in the
image.

- `src/`: the crate `plumbing`, which the Rust programs build with, installed
  as a crate of Fedora's registry (`shapebit-plumbing`).
- `make/package.mk`: what every package's Makefile does alike
  (`shapebit-plumbing-make`): the paths under `DESTDIR` and `PREFIX`, `help`,
  the test levels, the shell extension (`install-shell-extension`), the catalogs
  (`install-translations`, `install-gettext`), and Cargo's `build`, `lock`,
  and `test`. Its head says how a Makefile uses it.

A package's Makefile names the package and what it declares, then includes
the rules:

```make
NAME := devices
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations ## Install into DESTDIR
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/devices.lua
```

Its spec BuildRequires `shapebit-plumbing-make`, which the image build makes
and installs before the other packages (images/desktop/Containerfile). In this
tree, the root Makefile, the tools, and testkit set `PLUMBING` to `make/`
here, so a change to the rules reaches every package at once.
