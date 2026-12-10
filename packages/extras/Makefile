# Extras: what is too large for the OS image, such as speech and language models.

NAME := extras
# Others' license texts, which the License tag does not name.
NOTICES := model-licenses
include $(or $(PLUMBING),/usr/share/shapebit/plumbing)/package.mk

install: install-shell install-translations install-gettext ## Install into DESTDIR
	install -Dm755 -t $(libexec) extra/extra
	install -Dm644 -t $(data) extra/extras.json
	install -Dm644 extra/extras.tmpfiles $(usr)/lib/tmpfiles.d/shapebit-extras.conf
	# Each model's texts as a component of its own: licenses/shapebit-ID.
	for model in model-licenses/*/; do \
	  install -d $(share)/licenses/shapebit-$$(basename $$model) && cp -r $$model. $(share)/licenses/shapebit-$$(basename $$model)/; done
