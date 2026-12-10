# Network: joining Wi-Fi networks and VPNs from the shell. The connection
# agent is Rust.

NAME := network
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: $(built) install-shell-extension install-translations ## Install into DESTDIR
	install -Dm755 -t $(libexec) $(PROGRAMS)/connection-agent
# What protects the computer on a network it does not trust: the firewall,
# no answering for its name, and authenticated time (protection).
	install -Dm644 -t $(data)/network protection/firewall.nft protection/chrony.conf
	$(call install-units,$(systemd)/system,protection/firewall.service protection/firewall-ssh.service)
	install -Dm644 protection/firewall.preset $(systemd)/system-preset/50-firewall.preset
	install -Dm644 protection/resolved.conf $(systemd)/resolved.conf.d/10-no-answers.conf
	install -Dm644 protection/chronyd.conf $(systemd)/system/chronyd.service.d/10-nts.conf
