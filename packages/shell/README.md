# Shell

The frame of ShapeBit's desktop, in [Quickshell](https://quickshell.org): the
package `shapebit-shell`. It follows the [demo](https://shapebit.software/demo/),
which decides where this README and the demo disagree; what a person sees is
in the [guide](../../guide/Desktop.md).

The shell holds only places, where extensions put what they add, and what
every place needs: the bars and the panel host, the hot corner, the frames of
Settings and of the list of keyboard shortcuts, the settings' store, the
theme, the shared controls, and the compositor's IPC. Everything a person
sees in it is an extension, from a package of its own: the clock, the sound,
the system menu, the lock screen, the wallpaper, and so on
([packages](../README.md)). The desktop's composition
([images/desktop](../../images/desktop/desktop.spec)) installs them all.

The session starts Hyprland through [UWSM](https://github.com/Vladimir-csp/uwsm),
with the compositor's configuration from [windows](../windows/); the shell is
one of the session's units, `shapebit-shell.service`.

## Extensions

A package adds to the shell with its QML, the module `qs.NAME` in the
shell's folder, and `extensions/NAME.qml`, an
[Extension](quickshell/services/arrangement/Extension.qml), which documents
every hook; [Extensions](quickshell/services/arrangement/Extensions.qml)
loads them all, so the shell names no extension. An extension says the
version of the API it is written for (`api`), and the shell leaves out one
that does not match.

| Place | What goes there | Hook | Shown by |
| --- | --- | --- | --- |
| Bar | items: buttons and widgets | `items` | the shell |
| Hot corner | items that do something with a tap | `items[id].tap` | the shell |
| Panel | opened by its item, or by its name | `items[id].panel`, `panels` | the shell |
| Screen | windows on every screen | `surfaces` | the shell |
| Settings | sections in groups, pages, rows | `sections`, `pages`, `rows` | the shell |
| Compositor | keyboard shortcuts | `shortcuts`, with `shortcuts.lua` | the shell |
| Activity | what an extension is doing now | `activity` | the hot corner, others |
| Welcome | steps | `welcome` | [welcome](../welcome/README.md) |
| Portal | what applications ask | `portals` | [portal](../portal/) |
| Banners | held back, as while sharing the screen | `quiet` | [notifications](../notifications/README.md) |
| Other extensions | services | `provides` | anyone |

Rules:

- **The shell imports no extension.** An extension imports the shell's
  modules and those of the packages it Requires, which conformance checks.
- **One that needs another** imports its module, `qs.OTHER`, and Requires its
  package; **one that works without it** asks `Extensions.provided(name)` and
  does without when it is null, as the shell asks for the backdrop.
- **The shell needs** `lock`, which the [lock](../lock/README.md) provides,
  for shortcuts on the lock screen, and `settings-entry`, the
  [account](../account/README.md)'s system menu, the way into Settings.
- **A new hook** goes into `Extension.qml` only when a second extension needs
  what the first asked for.
- What an extension adds that would do nothing, a misspelled key, a group or
  bar that is not there, a name that another takes, or what the shell needs
  and nothing provides, the shell logs as `Extensions: `
  ([extensions.js](quickshell/services/arrangement/extensions.js)), which
  openQA fails on.

**Extensions keep the shell up.** Every call into an extension's code, a
tap, a shortcut, what it provides, is guarded, and what it throws goes to the
journal. The shell says it is alive to systemd's watchdog every few seconds,
from the thread that draws it, so one that stops answering starts again; one
that fails again and again gives way to safe mode (`shapebit-shell-safe.service`),
with only the extensions it needs (its defaults' `essential`). Each extension
is on unless the person turned it off, in Settings > Extensions or with
`desktop-extensions` ([command](command/desktop-extensions)), which lists
them, turns them on and off, and shows what went wrong in one; Settings says
nothing of errors. Each one's package says so with `Provides:
shell-extension(NAME)`, and one with a part that works without the shell puts
its extension in a subpackage, `NAME-shell` ([packages](../README.md)). The
person's own extensions run apart from the shell
([user-extensions](../user-extensions/README.md)).

## Bars and items

Bars are data: each one of the shell's settings' `bars`, with its edge, its
style (a `band` across the screen, or `floating` a gap off it), its fill, its
size, and its screens. An item goes where its extension places it (`place`),
then where the shell's defaults put it, then where the person moved it; each
has a record ([bars.js](quickshell/services/arrangement/bars.js)): its bar,
where it aligns there (start, center, or end), its order, whether it is
hidden, its size, whether it always shows, and its screens. Settings > Bars
changes them, and an item's own options, which its extension adds.

## Accessibility

Every control the shell and its extensions draw takes the keyboard (Tab, and
Super+B for the bars, ShellBar.qml) and gives a screen reader its role, name,
and state; the keyboard's focus shows as a ring in the accent
(controls/FocusRing.qml). A shared control does this itself; anything else
that answers a click is a `Press` (controls/Press.qml), or says, in a comment
starting "Pointer only:", what does the same without a pointer
([test_accessible.py](tests/test_accessible.py)). Text sizes go through
`Theme.fontSize`, which follows Settings > Accessibility > Text size, and
animations through `Theme.duration`, which Reduce motion ends. The rest of
accessibility is the extension [accessibility](../accessibility/README.md).

## Settings

Each extension's settings by default are its `defaults.json`, installed
beside its QML as `/usr/share/shapebit/shell/NAME/defaults.json`, and the
shell's as `shell/defaults.json`; one name is one file's, so none can
overwrite another's. The person's file,
`~/.config/shapebit/NAME.json`, holds only what differs from them, made with
the first change and gone when nothing differs, so a changed default reaches
everyone who has not changed it
([SettingsFile](quickshell/services/preferences/SettingsFile.qml),
[store.js](quickshell/services/preferences/store.js)). The shell's own,
`shell.json`, are the bars, the items' records, the accent, the windows'
corners, edges, and gaps, and the quick actions; Settings > Bars > Reset
bars, appearance, and windows takes them back to their defaults, and leaves
the extensions' alone. A row that differs from its default has a Reset of its
own. A file of an earlier shape is brought up to date once (`legacy`,
`migrate`).

Settings is a window, not a layer over the desktop
([SettingsWindow](quickshell/settings/SettingsWindow.qml)): the compositor
tiles and focuses it as any other, and nothing closes it but the person.
It has Quickshell's application id, `org.quickshell`, which
`Compositor.appOf` takes for [settings-entry/settings.desktop](settings-entry/settings.desktop): its name
and icon in the dock and the window switcher, and its entry in Apps. Closed, it is only hidden, and `Settings.open("")`
opens it where it was; a caller that means a place passes its section.

Workaround for Qt 6.11: its QML engine's count of unmanaged memory can wrap
below zero, and it then collects garbage at almost every allocation, which
froze the shell for seconds. [shell.qml](quickshell/shell.qml) holds 16 MB of
string (`ballast`) to keep the count above zero, and Settings keeps its
sidebar and pages until they really change (`keep()`). Remove both once Qt
is fixed.

## Development

`make lint validate` checks the shell and the compositor's configuration;
`make simulate` shows the shell in a window, on fake system services, and
`make sync` puts a change into a running ShapeBit, the VM or this computer;
`make watch` does either at every save, and the shell reloads in place
([development](../../tools/README.md)). The shell lints alone, without any
extension; an extension's lint has the shell's modules and the others'.

## Layout

`quickshell/` is the Quickshell configuration, each folder a QML module,
`qs.<folder>`, whose `qmldir` lists every file: `services/` (singletons, the
one module `qs.services`, in folders that its `qmldir` lists:
`arrangement/`, the extensions and the bars; `preferences/`, the settings
and the theme; `compositor/`, Hyprland's IPC and the shortcuts),
`controls/`, `bar/`, `settings/`, and `dialogs/`; and `extensions/`, empty
here, where packages add theirs. [command](command/) is `desktop-extensions`;
`shapebit-shell.service` and `shapebit-shell-safe.service` run it with the session, and
`defaults.json` is its settings by default.

## Not yet implemented

- Settings has only what works: no first day of the week.
- People cannot add or remove bars in Settings, only change those there are.

## Planned

- **User extensions grow**, without a new design, when a real extension
  needs it ([user-extensions](../user-extensions/README.md)): more kinds of
  rows, such as a graph or a grid; their actions, which the person binds to
  keys in Settings; distribution, as a signed archive or a Flatpak, whose
  sandbox, permissions, and updates take the host's place; developer mode,
  trusted QML inside the shell, off by default, for full power; and built-in
  extensions that need no QML of their own using the same lines, so that
  there is one API.
- **Radial context menus** for the shell and ShapeBit's own apps; others keep
  theirs. They open on the secondary button, the Menu key, or a long press;
  press, move into a wedge, and release runs it, and releasing in the center
  keeps the menu open. At most eight wedges, each in a fixed direction for its
  kind of object, never reordered: the primary action on top, destructive ones
  in a consistent lower sector; unavailable ones stay, disabled; at most two
  levels. Near an edge the ring shifts inward, never the pointer. The keyboard
  works throughout, nothing depends on color, motion, or speed, and the menu
  never times out.
- **Shelf**: a temporary place for things across workspaces, cleared at
  logout. Only explicit actions add to it (a drag, **Send to Shelf**), never
  the clipboard; files stay references, other things become copies under one
  size limit, never evicted silently. It opens from a screen edge or a
  shortcut, over the windows, and removing has Undo.
- **Gaze input**: a key or button moves the pointer to the latest stable gaze
  point; looking alone never moves or clicks anything. Camera frames and gaze
  data stay in memory, unreadable by apps and the assistant; an indicator
  shows while tracking, which stops on the login and lock screens. It needs
  calibration per display.
