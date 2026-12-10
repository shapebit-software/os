# Themes

The desktop's palette and themes, and the QML module that reads them: the
package `shapebit-themes`.

## Goals

- One place names every color: the [palette](palette.toml). Everything else
  plays a role: the surface of a window, the text on a popover, a mark on the
  wallpaper.
- A theme says which colors play which roles. It may set only a few; the
  rest come from the theme it extends, else from ShapeBit's of its kind.
- The parts of the desktop know role names, not colors or how themes are
  stored: they read themes through the module `Themes` and the files below.

## Structure

| Path | What it is |
| --- | --- |
| `palette.toml` | Every color by name; the accents to choose from; the pens and the signals (warnings, recording), which no theme changes. |
| `builtin/` | ShapeBit Light and ShapeBit Dark, the appearances' defaults, and ShapeBit Night, the night glass of the login screen, the lock screen, and the installer. |
| `schema/` | The format, `theme-1.schema.json`, and `resolve.py`, which checks a theme and resolves it into JSON. |
| `Themes/` | The QML module: `Themes.named(id)`, the accents, the signals, the pens; `Roles`, the role names. |
| `importing/` | `theme-import`, which checks a person's own theme and keeps it, and lists the themes to choose from. |
| `shell-extension/` | The shell extension `qs.themes` (the subpackage `shapebit-themes-shell`, with `theme-import`): Light theme and Dark theme in Settings > Appearance, and the Themes page, whose tiles show each theme under the pointer for a moment (`Theme.previewTheme`) and add or delete one's own. |

A theme is TOML: `version`, `title`, `kind` (`light` or `dark`), and
optionally `extends`, `authors`, its own `[colors]`, and the sections, each
a set of roles: `[window]`, `[popover]`, and `[bar]`, the bars and what
else the shell draws over the wallpaper. A role is a color by name, from the theme's
colors or the palette, or hex, or either at an opacity,
`{ color = "grey0", alpha = 0.12 }`. The schema lists the roles; `Roles.qml`
says what each is for. The built-in themes' titles are in English, and the
shell translates them (`ThemeSettings.titleOf`); one's own keep theirs.

## How it is read

`resolve.py` resolves the palette and the built-in themes into JSON,
`palette.json` and `builtin/*.json`, with every color as `#rrggbb`, or
`#aarrggbb` with an opacity, and every role a theme leaves out filled in.
They are committed beside their TOML, so the source tree reads as the
installed system does; `make themes` writes them, and `test_themes.py`
fails when one is out of date. The image installs all of it in
`/usr/share/shapebit/themes`, and the module in Qt's own folder.

The module reads the JSON when it loads, before anything is drawn: beside
its folder in the source tree, else in `/usr/share/shapebit/themes`. QML reads
local files only with `QML_XHR_ALLOW_FILE_READ=1`, which the session gets
from `environment.d` (`themes.environment.conf`), and the login screen and
the installer from their own units. The portal reads `palette.json` for the
accent it hands to applications. What cannot read the files keeps a copy that
names the color in the palette: the boot splash, the console's colors in
`kargs.d`, and the compositor.

## Whose themes

`Themes.named(id)` looks for a theme in three places, in order: the person's
own, `~/.local/share/shapebit/themes`; the system's, which packages add,
`/usr/share/shapebit/themes`, each theme's TOML with its JSON resolved;
and ShapeBit's, `builtin/`. The shell's settings choose one for the light
appearance and one for the dark (`lightTheme`, `darkTheme`); a theme that is
gone, or of the other kind, gives way to ShapeBit's of that kind.
Each theme colors its bars once, in its kind (`[bar]`). Each bar's
`colors` (the shell's `bars`) says whose show: by the "Wallpaper", the light
theme's over a light edge and the dark theme's over a dark one, both at
once; the "Theme"'s, the shown theme's; or always "Light" or "Dark", the
light or the dark theme's; the dock's buttons on that theme's glass
(`surface`). In Settings, the appearance is called Theme.

`theme-import add FILE` keeps a person's theme: it refuses one that is not
TOML, is larger than 64 KB, takes a name of ShapeBit's (`shapebit-…`) or the
system's, fails the schema, or whose main text reads at less than 4.5 to 1
(WCAG AA) on its windows, its popovers' glass, or as marks on the
wallpaper. It keeps the TOML as added and its JSON beside it, under an id
made from the file's name; adding a file of the same name again replaces
it. `remove ID` takes away one of the person's own, and `list` gives the
themes to choose from, ShapeBit Night aside.

## Guidelines

- A new color goes in the palette; a new use of one is a role, added to the
  schema and `Roles.qml` together, and to the themes that need it.
- No part names a color of its own: each one's `Theme.qml` takes roles from a
  theme, and `test_themes.py` checks it, as it checks that text reads on
  each surface, the accents, and the copies.
