# Accessibility: the screen reader, zoom, filters, the keyboard's and the
# pointer's aids, the on-screen keyboard, and live captions. The compositor's
# plugin (keys/) is built against the Hyprland the image has, whose headers
# hyprland-devel holds; the on-screen keyboard's helper is Rust.

NAME := accessibility
# The plugin's sources, installed as the plugin they build (conformance).
BUILD_ONLY := keys/plugin.cpp keys/monitor.cpp keys/aids.cpp keys/monitor.hpp keys/aids.hpp
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

LIBDIR   ?= $(PREFIX)/lib64
CXX      ?= g++
CXXFLAGS ?= -O2 -g
PLUGIN_DEPS := hyprland pixman-1 libdrm sdbus-c++ xkbcommon

.PHONY: plugin

# Always built anew: the source archive gives every file the same time, so
# make could not tell a plugin left in the folder from a new one.
plugin: ## Build the compositor's plugin
	$(CXX) -std=c++23 -shared -fPIC $(CXXFLAGS) $(shell pkg-config --cflags $(PLUGIN_DEPS)) \
	  -o keys/accessibility.so keys/plugin.cpp keys/monitor.cpp keys/aids.cpp $(shell pkg-config --libs sdbus-c++) $(LDFLAGS)

install: plugin $(built) install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 keys/accessibility.so $(DESTDIR)$(LIBDIR)/shapebit/accessibility.so
	install -Dm644 -t $(data)/accessibility/filters filters/*.frag
	install -Dm644 compositor/compositor.lua $(data)/compositor/shortcuts.d/accessibility.lua
	install -Dm644 compositor/login.lua $(data)/accessibility/login.lua
	$(call install-units,$(userunit),screen-reader.service)
	install -Dm755 $(PROGRAMS)/on-screen-keyboard $(libexec)/on-screen-keyboard
