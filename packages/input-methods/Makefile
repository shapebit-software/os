# Input methods: Fcitx5 in the session, for every key typed into a text field.
# A plain GNU Makefile: install into DESTDIR under PREFIX, and run this
# package's own tests.

PREFIX   ?= /usr
DESTDIR  ?=
usr      := $(DESTDIR)$(PREFIX)
userunit := $(usr)/lib/systemd/user

.PHONY: help install test-unit test-integration
.DEFAULT_GOAL := help

help: ## List the targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'

# A level with no tests passes (pytest's exit status 5).
test-unit: ## Run the unit tests
	python3 -m pytest -m unit . || test $$? = 5

test-integration: ## Run the integration tests
	python3 -m pytest -m integration . || test $$? = 5

# The unit starts with the session, and when a program first calls Fcitx5
# over D-Bus: dbus-broker activates a name only through a systemd unit, by
# the alias dbus-NAME.service.
install: ## Install into DESTDIR
	install -Dm644 -t $(userunit) input-methods.service
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../input-methods.service $(userunit)/graphical-session.target.wants/input-methods.service
	ln -sf input-methods.service $(userunit)/dbus-org.fcitx.Fcitx5.service
	install -Dm644 environment.conf $(usr)/lib/environment.d/60-input-methods.conf
	install -Dm644 fcitx5.conf $(usr)/share/desktop/input-methods/fcitx5/config
