# Homes: each person's encrypted home (systemd-homed).

NAME := homes
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: ## Install into DESTDIR
	install -Dm644 homed/storage.conf $(systemd)/homed.conf.d/10-storage.conf
	install -Dm644 homed/selinux-labels.conf $(systemd)/system/systemd-homed.service.d/10-selinux-labels.conf
	install -Dm755 sizes/home-sizes $(usr)/libexec/shapebit/home-sizes
	$(call install-units,$(systemd)/system,sizes/home-sizes.service sizes/home-sizes.timer)
	install -Dm644 sizes/user-sizes.conf $(systemd)/system/user@.service.d/10-home-sizes.conf
	install -Dm644 homed/homes.preset $(systemd)/system-preset/50-homes.preset
	install -Dm644 sizes/home-sizes.preset $(systemd)/system-preset/50-home-sizes.preset
