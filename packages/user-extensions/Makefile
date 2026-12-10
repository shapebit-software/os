# User extensions: the person's own extensions, apart from the shell. The
# host is Rust.

NAME := user-extensions
# Its module's folder in the shell's: qs.userextensions, as QML names allow.
SHELL_MODULE := userextensions
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: $(built) install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(PROGRAMS)/extension-host
	$(call install-units,$(userunit),extension-host.service)
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../shapebit-extension-host.service $(userunit)/graphical-session.target.wants/shapebit-extension-host.service
# For those who write one: the helper, and an example to start from
# (shapebit-extensions dev /usr/share/shapebit/extension-example).
	install -Dm644 sdk/extension.py $(python)/shapebit/extension.py
	install -Dm644 -t $(data)/extension-example example/manifest.json
	install -Dm755 -t $(data)/extension-example example/counter.py
