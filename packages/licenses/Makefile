# Licenses: Settings > Licenses, and the notices some packages lack.

NAME := licenses
BUILD_ONLY := notices/collect.py
# Others' license texts, which the License tag does not name.
NOTICES := notices
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm755 -t $(libexec) licenses
# The texts that no source RPM of their package holds (notices/collect.py).
	for f in $$(cd notices && find . -mindepth 2 -type f -not -path '*/__pycache__/*'); do install -Dm644 notices/$$f $(share)/licenses/$$f; done
