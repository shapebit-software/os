# Language

The shell in each person's language, and the settings of language: the
package `shapebit-language`, the QML module `Translations`
([Translations/](Translations/)), which loads every package's catalog for
the language into the shell and switches it at once, and the folder the
catalogs are in; and `shapebit-language-shell`, the shell extension
([shell/](shell/extension.qml)): the input language on the bars, the keyboard
layouts to switch between, Settings > Language & Region, and Settings >
Keyboard. The clock adds the time's rows to Language & Region
([clock](../clock/README.md)). Quickshell's engine loads no catalogs itself
([quickshell#1081](https://github.com/quickshell-mirror/quickshell/pull/1081)
would); the module goes once it does. The plan is issue #57.

[Keyboard](shell/Keyboard.qml) keeps the layouts chosen and the keyboard's
settings, in `~/.config/desktop/language.json`, and gives them to the
compositor ([keyboard.js](shell/keyboard.js)): how keys repeat, the key for
special characters (xkb's Compose), and whether each window keeps its own
layout, which the shell switches to as the window takes the focus, since the
compositor has one layout for all. Input methods, such as pinyin, are
keyboards of the same list: the compositor has their layout in their place,
and Fcitx5 the whole list and the active one, over D-Bus
([input-methods](../input-methods/README.md));
[Locales](shell/Locales.qml) keeps each person's language and formats, which
the shell takes at once and applications from the next sign-in, through
systemd's `environment.d` (`language.conf`, `formats.conf`;
[locales.js](shell/locales.js)), and changes the system's language, which
the login screen and new people get, through localectl. A person chooses
from the languages there are catalogs of.

## The shell's language at first

At first what Settings wrote since sign-in, `language.conf`, so that a shell
started again is in it already; one with no language in it is the system's,
`/etc/locale.conf`. Without it, the session's, as gettext reads it:
`LANGUAGE`, a list such as `bg:en`, unless the locale is `C`; then the first
of `LC_ALL`, `LC_MESSAGES`, and `LANG`. A locale such as `bg_BG.UTF-8` is the
folder `bg_BG`, then `bg`; a language without catalogs is English. The Python
helpers read it the same way. `Translations.language` sets it, and
`Translations.languages` lists those there are catalogs of.

A change of language in Settings switches the shell's words in place: the
module loads the catalogs and retranslates every `qsTr` once. Only a change
of the layout's direction, to or from Arabic, reloads the shell, once
`language.conf` is written ([locales.js](shell/locales.js), `nextCatalog`),
since every window is laid out in its direction as it is made. A cover hides
the reload ([LanguageCover.qml](shell/LanguageCover.qml)) until the new shell
has settled. Settings stays open across it.

A word worked out outside a binding, such as in a handler or kept in a
property set once, stays in the language it was worked out in until the
shell starts again: keep `qsTr` in bindings.

## Languages written right to left

In Arabic, the module mirrors every window (`LayoutMirroring`): anchors,
rows, and grids run from the right, and so do text and its alignment.
Everything that reads in a direction mirrors: Settings and its sidebar, the
bars' start and end, panels, dialogs, Welcome, the lock and login screens,
sliders, switches, and progress. What is the screen's or has no direction
does not: where windows and displays are (the workspace maps, the window
tabs, the display arrangement, the resize lines), what a screenshot picks and
its markup, the hot corner, the keyboard's keys, a battery's picture, the
hues, and Latin text such as code.

- An item placed along x mirrors with `Mirror.x(item, x)`, or anchors to its
  parent's left with a margin; one centered, or as wide as its parent less
  equal margins, needs nothing.
- An item that does not mirror says so, "not mirrored", on its line, in the
  comment over it, or in the file's first comment; such a file turns the
  mirroring off, on its root (`LayoutMirroring.enabled: false` and
  `childrenInherit`), or in a window with `NotMirrored`.
- `sbd lint` fails on a place along x that does neither
  ([lint.py](../../tools/dev/lint/lint.py)).
- `sbd shots` takes pictures of the shell's surfaces in English and Arabic,
  to compare them ([simulator](../../tools/dev/simulator/README.md)).

## How a package is translated

Its strings are marked with `qsTr()`, and its catalogs are gettext `.po`
files in its `translations/` folder, one a language (`zh_CN.po`, `es.po`,
`de.po`, and so on), and `en.po`, which holds only plural forms, so that a string missing in another
language still reads as English does ("1 file", "2 files"). English is the
source text as the code writes it.

- `sbd translations-update` (`PACKAGE=` for some) writes the catalogs
  straight from the code, with lupdate, and keeps what is translated;
  `sbd translations` shows how much of each language is; `make validate`
  fails on a catalog msgfmt finds broken, never on what is missing
  ([translations.py](../../tools/dev/translations/translations.py)).
- An `extension.qml` with strings names the extension in
  `pragma Translator: "NAME"`: Qt looks a string up by the name of the file
  it runs from, which is `extensions/NAME.qml`.
- The package installs each, compiled, as
  `/usr/share/desktop/translations/LANGUAGE/PACKAGE.qm`, and lists the `.po`
  files in `CONVERTED`:

  ```make
  	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
  	  install -d $(usr)/share/desktop/translations/$$l; \
  	  lrelease-qt6 -silent $$po -qm $(usr)/share/desktop/translations/$$l/NAME.qm; done
  ```

  Drafts, entries marked fuzzy, are compiled in too, so that a language
  no one has reviewed yet still shows (`sbd translations` counts them).

Strings are whole sentences: `qsTr("%1 is on").arg(name)`, never pieces joined
together; `qsTr("%n file(s)", "", n)` for a number; the same words that mean
different things tell themselves apart, `qsTr("Open", "verb")`; and `//:` on
the line above says where a string appears, for the translator.

## Languages, drafts, and the glossaries

ShapeBit speaks fifteen languages: English, Chinese (Simplified), Spanish,
Arabic, French, Russian, Portuguese (Brazil), Indonesian, Japanese, Korean,
Turkish, German, Italian, Polish, and Bulgarian. A catalog for another one
is a new file in every package's `translations/`, from a line in `LANGUAGES`
in translations.py, with its plural forms; its main locale in
[locales.js](shell/locales.js) (`mainLocales`), its name for the assistant
([assistant](../assistant/daemon/translations.rs)), the apps' translations
([app-install](../apps/flatpak/app-install)), the shots
([shots.py](../../tools/dev/simulator/shots.py)), and a glossary.

A translation an AI writes is a draft, marked `#, fuzzy`: it shows, and
`sbd translations` counts it apart. A person who reviews it removes the flag;
a translation without it is never changed or deleted by a tool or an AI. When
the English changes, `sbd translations-update` keeps the old translation as a
draft, with the old English beside it (`#| msgid`), for the reviewer.

[glossaries/](../../tools/dev/translations/glossaries/) holds each language's fixed terms (`english`,
`translation`, tab-separated) and its style in comments: how the person is
addressed, buttons, quotes, and the names kept as they are. Drafts and
reviews follow it; a term changes there first.

## How a helper is translated

A Python helper marks what people read with `_()`, and a table made before
it is shown with `N_()`, which marks only; what only the AI model reads, such
as a tool's description, stays English. Its messages go in the package's same
`.po` files, without a context, beside the QML's: `sbd translations-update`
extracts them with xgettext and keeps what is translated. The module
`desktop_translations` ([helpers](helpers/desktop_translations.py)) reads the
person's language from Settings' `language.conf` at each call, so a service
that runs all session follows a change at once:

```python
try:
    from desktop_translations import Translator
except ImportError:  # without shapebit-language, as in its tests: English
    Translator = None
_ = Translator("NAME").gettext if Translator else str
N_ = str

_("Remove {name}").format(name=name)
```

The package requires `shapebit-language` and installs each catalog, compiled,
as `/usr/share/desktop/locale/LANGUAGE/LC_MESSAGES/NAME.mo`:

```make
	for po in $(wildcard translations/*.po); do l=$$(basename $$po .po); \
	  install -d $(usr)/share/desktop/locale/$$l/LC_MESSAGES; \
	  msgfmt --use-fuzzy -o $(usr)/share/desktop/locale/$$l/LC_MESSAGES/NAME.mo $$po; done
```

A Rust service marks its messages `tr()` and reads the same catalogs the same
way, with a reader of its own ([portal](../portal/backend/translations.rs)).

## Outside the session

Two programs run before anyone signs in, so they cannot read a person's
`language.conf`, and their catalogs live apart; `sbd translations` writes and
counts them as any other's:

- The **login screen** ([login](../login/)) is an SDDM theme: its catalogs
  install, compiled, as `translations/LANGUAGE.qm` in the theme's folder, which
  `metadata.desktop` names (`TranslationsDirectory`), and SDDM loads the one
  of the system's language.
- The **installer** ([installer](../installer/)) compiles its catalogs into
  itself (`qt_add_lrelease`), and speaks the language picked on its first page
  at once (`Backend.setLanguage`). The backend's technical errors stay English;
  the reasons a disk cannot be used are marked `QT_TRANSLATE_NOOP("Disks", …)`
  and translated where shown.

## Checked by hand

What the tests cannot see, checked once, with Fedora 45's packages.

- **Bulgarian letter shapes** (2026-12-04). IBM Plex draws д, л, к, т and
  others the Bulgarian way (its `locl` for Bulgarian) whenever the text is
  Bulgarian, with no font setting: Qt, and so the shell and the login
  screen, takes the language from the process's locale (`LANG=bg_BG.UTF-8`;
  a language chosen while the shell runs shows them from the next sign-in);
  Pango, and so GTK, from the locale too, and from text marked Bulgarian in
  any locale. Russian text keeps the Russian shapes. To see it:
  `LANG=bg_BG.UTF-8 pango-view --font="IBM Plex Sans 36" --text="дълж кт"`,
  then with `ru_RU.UTF-8`.
- **Font chains** (2026-12-04), with `fc-match`: each role's IBM Plex first,
  then Noto (`fc-match "sans-serif:charset=1fb6"`, polytonic Greek, is Noto
  Sans; Greek in the terminal is Noto Sans Mono, as Plex Mono has none), and
  emoji from Noto Color Emoji. A person's choice comes first only if the
  system's rules load after `50-user.conf` and it is as strong as they are
  ([fonts](../fonts/README.md)).
- **Session and Flatpak:** still to check: a Bulgarian interface with Polish
  formats on an English system, in the shell, an app opened from the
  launcher, a D-Bus-activated service, and `.desktop` names; and which
  translations and fonts Flatpak apps get.
