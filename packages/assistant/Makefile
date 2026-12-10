# The assistant: answers and actions, on the computer or online. The service
# is Rust, built with CARGO_FEATURES, such as online for its tests' providers.

NAME := assistant
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

CARGO_FEATURES ?=
CARGO_FLAGS = $(if $(CARGO_FEATURES),--features $(CARGO_FEATURES))
# Its unit tests run without the features, and again with online's.
CARGO_TEST_FLAGS :=

.PHONY: test-online

test: test-online
test-online: lock
	cargo test --offline --features online

install: $(built) install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm755 $(PROGRAMS)/assistant $(libexec)/assistant
	install -Dm644 -t $(data)/assistant inference/models.json
	install -Dm644 -t $(data)/assistant/skills $(wildcard skills/*.md)
	$(call install-units,$(userunit),daemon/assistant.socket daemon/assistant.service inference/language-model@.socket \
	  inference/language-model@.service inference/language-model-ready@.service inference/llama-server@.service)
	install -d $(userunit)/sockets.target.wants
	ln -sf ../shapebit-assistant.socket $(userunit)/sockets.target.wants/shapebit-assistant.socket
	install -Dm644 shortcuts.lua $(data)/compositor/shortcuts.d/assistant.lua
