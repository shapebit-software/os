# Input methods: Fcitx5 in the session, for every key typed into a text field.

NAME := input-methods
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

# The unit starts with the session, and when a program first calls Fcitx5
# over D-Bus: dbus-broker activates a name only through a systemd unit, by
# the alias dbus-NAME.service.
install: ## Install into DESTDIR
	$(call install-units,$(userunit),input-methods.service)
	install -d $(userunit)/graphical-session.target.wants
	ln -sf ../shapebit-input-methods.service $(userunit)/graphical-session.target.wants/shapebit-input-methods.service
	ln -sf shapebit-input-methods.service $(userunit)/dbus-org.fcitx.Fcitx5.service
	install -Dm644 environment.conf $(usr)/lib/environment.d/60-input-methods.conf
	install -Dm644 fcitx5.conf $(data)/input-methods/fcitx5/config
