# Splash: the boot splash, and its hand-off to the login screen.

NAME := splash
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

# The theme takes the images of Fedora's spinner theme, except its watermark,
# where that theme is installed (in the image build: the spec's BuildRequires).
spinner := $(filter-out %/watermark.png,$(wildcard /usr/share/plymouth/themes/spinner/*.png))

install: ## Install into DESTDIR
	install -Dm644 30-splash.toml $(usr)/lib/bootc/kargs.d/30-splash.toml
	install -Dm644 plymouth/boot.plymouth $(share)/plymouth/themes/shapebit/shapebit.plymouth
	install -Dm644 -t $(share)/plymouth/themes/shapebit plymouth/watermark.png
	$(foreach image,$(spinner),ln -sf ../spinner/$(notdir $(image)) $(share)/plymouth/themes/shapebit/;)
	install -Dm644 sddm-splash.conf $(systemd)/system/sddm.service.d/10-splash.conf
