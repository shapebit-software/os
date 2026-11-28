# Splash: the boot splash, and its hand-off to the login screen.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
share    := $(usr)/share
systemd  := $(usr)/lib/systemd

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit tests || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration tests || test $$? = 5

# The theme takes the images of Fedora's spinner theme, except its watermark,
# where that theme is installed (in the image build: the spec's BuildRequires).
spinner := $(filter-out %/watermark.png,$(wildcard /usr/share/plymouth/themes/spinner/*.png))

install: ## Install into DESTDIR
	install -Dm644 system/30-splash.toml $(usr)/lib/bootc/kargs.d/30-splash.toml
	install -Dm644 -t $(share)/plymouth/themes/boot data/boot.plymouth data/watermark.png
	$(foreach image,$(spinner),ln -sf ../spinner/$(notdir $(image)) $(share)/plymouth/themes/boot/;)
	install -Dm644 system/sddm-splash.conf $(systemd)/system/sddm.service.d/10-splash.conf
