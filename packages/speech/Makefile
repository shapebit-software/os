# Speech: what is said, written down, for dictation, the assistant, and
# captions. The programs are Rust; speech-engine needs sherpa-onnx's
# development files, and the tests build it with made-up models
# (fake-engine).

NAME := speech
# What the engine's build reads the C APIs of sherpa-onnx and ONNX Runtime through (engine/build.rs).
BUILD_ONLY := engine/models.h
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

# As the spec builds them; the unit tests run with the made-up models, in a
# folder of their own.
CARGO_FLAGS := --features sherpa
CARGO_TEST_FLAGS = --features fake --target-dir $(CARGO_TARGET_DIR)/fake

.PHONY: hear fake-engine

hear: lock ## Build hear alone
	cargo build --release --offline --bin hear

fake-engine: lock ## Build speech-engine with made-up models, for the tests
	cargo build --release --offline --features fake --bin speech-engine --target-dir $(CARGO_TARGET_DIR)/fake

install: $(built) ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(PROGRAMS)/hear $(PROGRAMS)/speech-engine
	$(call install-units,$(userunit),engine/speech-model.socket engine/speech-model.service)
	install -d $(userunit)/sockets.target.wants
	ln -sf ../shapebit-speech-model.socket $(userunit)/sockets.target.wants/shapebit-speech-model.socket
