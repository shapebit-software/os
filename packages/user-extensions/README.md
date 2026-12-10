# User extensions

The person's own extensions of the shell, apart from it: the package
`shapebit-user-extensions`. None can crash, freeze, or slow the shell, or
reach the network or the person's files without leave, and one is written in
any language.

An extension is a program that says, as lines on its output, what the shell
shows of it, and hears, as lines on its input, what the person did there.
[extension-host](src/main.rs), a user service, runs each one that is on in
bubblewrap, within a systemd scope's limits ([sandbox.rs](src/sandbox.rs)),
checks what it says ([protocol.rs](src/protocol.rs)), and is all the shell
hears of it. The sandbox passes the person's language (`LANG`, and
`LC_MESSAGES` and `LANGUAGE` when set), so an extension translates its own
words; [bridge](shell-extension/) (`qs.userextensions`, a shell extension, which
the shell listens for the host with) draws it as ordinary items, panels, and
Settings rows. The shell itself does not change.

## An extension

A folder in `~/.local/share/shapebit/extensions/ID/`, named for its id, with
`manifest.json` and its program:

```json
{ "id": "org.example.weather", "name": "Weather", "version": "1.2", "api": 1,
  "exec": "weather.py", "permissions": { "network": true } }
```

The id has a dot, so it never takes a built-in extension's name; `exec` is in
the folder. It runs with the system's programs, read-only, its folder,
read-only, as `/app`, and its data folder, which it writes, as its home,
`/data` (`~/.local/share/shapebit/extension-data/ID/`); and nothing else: no
network, no D-Bus, none of the person's files, no other process. A
permission adds one thing, once the person agrees, as Settings > Extensions
and `shapebit-extensions enable` ask:

| Permission | Gives |
| --- | --- |
| `"network": true` | the network |
| `"files": ["Documents", "Music:rw"]` | those folders, as `/data/NAME`, read-only unless `:rw`: Desktop, Documents, Downloads, Music, Pictures, Videos |
| `"window": true` | the display, for a window of its own; the compositor lets only capture's programs and the portal see the screen, which the sandbox holds as empty files |

An update that asks for more is off until the person agrees again.

## What it says, and hears

One JSON object a line. First `{"hello": {"api": 1}}`, within 10 seconds;
then what it shows, each of which replaces what it said of that before, so
it can say it again at any time, as after a restart:

| Line | What |
| --- | --- |
| `{"item": {"id", "label", "icon", "tooltip", "badge", "panel", "place"}}` | an item for the bars, up to 4; `icon` a theme's icon name or its own PNG or SVG; `place` as the shell's, `{bar, align, order, size}`; `panel` the panel it opens |
| `{"panel": {"id", "rows": [...]}}` | a panel, up to 50 rows; it always shows the extension's name |
| `{"settings": {"rows": [...]}}` | its section of Settings, in the Extensions group |
| `{"notify": {"summary", "body"}}` | a notification, under its name, up to 5 a minute |
| `{"remove": {"item"}}` or `{"remove": {"panel"}}` | takes one away |

A row is `{"kind", "label", "detail"}` and what its kind needs: `value`
(`value`), `info`, `toggle` (`id`, `on`), `choice` and `select` (`id`,
`options`, `selected`), `slider` (`id`, `value` from 0 to 1), `button`
(`id`, `action`), `progress` (`value`), `image` (`picture`, its own PNG or
SVG), `list` (`id`, `entries` of `{id, label, detail, icon}`). There is no
secret field, so that none passes for the system.

It hears `{"event": {...}}`: `{"tap": ITEM, "screen"}` for an item without
a panel, `{"panel": PANEL, "open": true|false}` as its panel opens and
closes, so it can update only while it shows, and `{"row": ID, "value"}` or
`{"row": ID, "entry": ID}` for what the person did to a row. Its input
ending means it is turned off: it ends.

What breaks these rules is dropped and said in the journal: an unknown key or
kind, a line over 64 KiB, a picture not its own or over 1 MiB, an item past
the fourth. Strings are cut to their length; the shell gets at most ten of
its states a second. One that ends is started again after 1, 5, then 30
seconds, and turned off after 5 failures in 10 minutes.

## Writing one

[extension.py](sdk/extension.py), as shapebit.extension, installed for Python,
writes and reads these lines; [example](example/) is one to start from, a
counter. `shapebit-extensions dev FOLDER` links a folder in place, turns it
on, and follows its log; `shapebit-extensions log ID` shows what went wrong.

## How it grows

Without a new design, when a real extension needs it: more kinds of rows,
such as a graph or a grid; its actions, which the person binds to keys in
Settings; distribution, as a signed archive or a Flatpak, whose sandbox,
permissions, and updates take the host's place; developer mode, trusted QML
inside the shell, off by default, for full power; and built-in extensions
that need no QML of their own using the same lines, so that there is one API.
