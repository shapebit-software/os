"""The desktop's helpers in the person's language: their catalogs, gettext's
.mo files, from /usr/share/locale/<lang>/LC_MESSAGES/shapebit-<package>.mo,
the domain named as the package's RPM.

    from shapebit.translations import Translator
    _ = Translator("assistant").gettext
    _("Remove {name}").format(name=name)

The language is the one Settings chose, read from its language.conf at each
call, so that a helper that runs all session follows a change at once; that
file with no language in it says the system's (/etc/locale.conf); without that
file, the environment's, as gettext reads it. A message without a
translation stays in English (packages/language/README.md)."""

import gettext
import os
import pathlib

__all__ = ["Translator", "languages"]

LOCALE = pathlib.Path("/usr/share/locale")
# A package's domain: its RPM's name.
PREFIX = "shapebit-"
# Where gettext looks, first first.
KEYS = ("LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG")
SYSTEM = pathlib.Path("/etc/locale.conf")


def read(path):
    """A file of NAME=value lines, or None without it."""
    try:
        text = pathlib.Path(path).read_text()
    except OSError:
        return None
    pairs = (line.split("=", 1) for line in text.splitlines() if "=" in line and not line.startswith("#"))
    return {key.strip(): value.strip().strip('"') for key, value in pairs}


def chosen(environment):
    """What Settings > Language & Region wrote, {LANGUAGE, LC_MESSAGES, LANG},
    or else the system's, or None without it (packages/language/shell-extension/locales.js)."""
    config = environment.get("XDG_CONFIG_HOME") or os.path.join(environment.get("HOME", "/"), ".config")
    settings = read(pathlib.Path(config, "environment.d", "language.conf"))
    if settings == {}:
        return read(SYSTEM) or {}
    return settings


def languages(environment=None):
    """The person's languages, first first, up to English, which needs no
    catalog: such as ["bg_BG.UTF-8", "bg"]."""
    environment = os.environ if environment is None else environment
    values = {key: environment.get(key, "") for key in KEYS}
    settings = chosen(environment)
    if settings is not None:
        values.update({key: settings.get(key, "") for key in ("LANGUAGE", "LC_MESSAGES", "LANG")})
    locale = values["LC_ALL"] or values["LC_MESSAGES"] or values["LANG"]
    # gettext ignores LANGUAGE under the C locale.
    if locale in ("", "C", "POSIX") or locale.startswith("C."):
        return []
    # LANGUAGE, when set, is the whole list.
    order = []
    for name in values["LANGUAGE"].split(":") if values["LANGUAGE"] else [locale]:
        if name.split(".")[0].split("_")[0] in ("en", "C", "POSIX"):
            break
        if name and name not in order:
            order.append(name)
    return order


class Translator:
    """A package's messages, in the language of the moment."""

    def __init__(self, package, folder=LOCALE, environment=None):
        self.domain, self.folder, self.environment = PREFIX + package, folder, environment
        self.loaded = {}

    def current(self):
        order = tuple(languages(self.environment))
        if order not in self.loaded:
            self.loaded[order] = gettext.translation(self.domain, self.folder, languages=list(order) or ["en"], fallback=True)
        return self.loaded[order]

    def gettext(self, message):
        return self.current().gettext(message)

    def ngettext(self, singular, plural, n):
        return self.current().ngettext(singular, plural, n)
