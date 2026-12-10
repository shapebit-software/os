# Extras: what is too large for the OS image, such as speech and language models.

NAME := extras
# Others' license texts, which the License tag does not name.
NOTICES := model-licenses
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell-extension install-translations install-gettext ## Install into DESTDIR
	install -Dm755 -t $(libexec) extra/extra
	install -Dm644 -t $(data) extra/extras.json
	install -Dm644 extra/extras.tmpfiles $(usr)/lib/tmpfiles.d/shapebit-extras.conf
	# Each model's texts in this package's folder, as licenses/shapebit-extras/ID.
	install -d $(share)/licenses/shapebit-extras && cp -r model-licenses/. $(share)/licenses/shapebit-extras/
