# ShapeBit Desktop

The desktop of ShapeBit OS: [Hyprland](https://hypr.land) as the compositor
and [Quickshell](https://quickshell.org) as the shell, following the
[demo](https://shapebit.software/demo/), which decides where this README
and the demo disagree. What a person sees is in the
[guide](../../guide/Desktop.md).

The session starts Hyprland through [UWSM](https://github.com/Vladimir-csp/uwsm),
which runs the session's systemd units (`graphical-session.target` and the
applications that start with every session, XDG autostart), with the
compositor's configuration from [windows](../windows/); the shell is one of
those units, `shell.service`.

The shell draws the wallpaper, the system bar and the dock (Apps, the
workspace maps, and the quick actions) with their panels, the tabs of the Tabs
and Accordion layouts, the handles that resize tiles, the way out of full
screen, Settings, and the lock screen. Beyond the demo, the system bar has
notifications (banners, and a panel with them by app, the downloads, and Do
Not Disturb), the display's brightness, and the battery with the power
profile, these two only where the computer has them, and the icons of the
applications running in the background, in the middle of the bar unless
moved: side by side, or stacked until the pointer is on them (Settings >
Shell); a click on one does what its application does for it, and a right
click opens its menu. The shell is also the session's polkit agent, which asks
for an administrator's password, its notification server, and, through the
portals, what applications ask: the file chooser, screenshots and what to
share, which capture's overlay shows (Features), and questions such as permissions, which
application opens a file, the person's details, running in the background,
launchers, and the wallpaper (the backends in `portal/backend/portal` and
`portal/screen-sharing/share-picker` hand it their questions). The portal backend also
passes applications' notifications to the shell, keeps the computer awake
through logind, and gives applications their settings. It runs
hypridle, which locks the screen and turns it off after the idle times in
Settings and locks it before the computer sleeps, and clipman, which keeps
copied text after the application it came from closes. Settings are kept in
`~/.config/desktop/settings.json`; the shell applies them to itself and to the
compositor. The displays' settings, their arrangement, mirroring, the primary
display, and each one's mode and scale, are also kept as monitor rules in
`~/.config/desktop/displays.lua`, which the compositor runs as it starts.

Dictation ([dictation](../dictation/README.md), Super+D) writes speech into
the application in use, and the assistant ([assistant](../assistant/README.md),
Super) answers and acts through typed actions; both run on the computer, with
their larger models as extras ([extras](../extras/README.md)).

Each bar can sit on any edge, and its items can move between the bars' zones
or off the bars, hidden, all but the system menu; buttons on the dock can be
half size, two to a slot (Settings > Shell, over `quickshell/services/arrangement/bars.js`). With the pointer, windows move only on the maps: drag a window's cell onto
another cell or map; double-click it for full screen (Super+F), which covers
the bars and ends from the button in the top right corner; right-click it to
close it (Super+Q).

The keyboard shortcuts are in [windows](../windows/compositor/shortcuts.lua), and a
feature's in its own `shortcuts.lua`, which the compositor loads from
`shortcuts.d`, each with a description; Super+/ shows them on a keyboard. Super moves the focus and,
with Shift, the window: the arrows to the tile or screen beside, Alt with
the arrows to the workspace before or after, and the numbers to a workspace
by its place. Alt+Tab opens the window switcher, Super+W the window menu,
Super+A Apps, and Super alone the assistant: a tap opens it, and held, it
listens.

Unlike the demo, the desktop has no Overview: workspaces come and go with
their windows. The session starts with one; dropping a window or an
application on the "+" that the strip shows while dragging makes another, up
to eight; a workspace goes away once it has no windows.

## Development

`make lint validate` checks the shell and the compositor's configuration;
`make simulate` shows the shell in a window, on fake system services, and
`make sync` puts a change into a running ShapeBit, the VM or this computer;
`make watch` does either at every save, and the shell reloads in place
([development](../../tools/README.md)).

Each folder of `quickshell/` is a QML module, `qs.<folder>`. Every QML file must be
listed in its folder's `qmldir`, and a file imports the other folders it uses.

## Layout

`quickshell/` is the Quickshell configuration: `services/` (singletons that hold
state, one module, `qs.services`, grouped in folders that its `qmldir` lists:
`devices/`, `session/`, `preferences/`, `arrangement/`, `compositor/`,
`portal/`, `applications/`; a file there imports `qs.services` for the others), `controls/`, `wallpaper/`, `bar/`, `windows/`, `settings/`, `lock/`,
`notifications/`, `dialogs/`; and `features/`, empty here, where features'
packages add theirs (below). The desktop's other parts are packages of their
own ([packages](../README.md)): the compositor is [windows](../windows/), the
portals' backend [portal](../portal/), and each feature that adds to the shell
says what in its `feature.qml`, beside its module's `qmldir`. Development tools are in
[tools](../../tools/README.md).

**Features add to the shell.** A feature's package installs its QML as the
module `qs.FEATURE` in the shell's folder, and `features/FEATURE.qml`, a
[Feature](quickshell/services/arrangement/Feature.qml): its Settings sections and pages, rows
for the shell's sections and pages, its items for the bars, its panels, what
it shows on every screen, its quick actions for the hot corner, its keyboard
shortcuts, what it is doing now, its steps of Welcome, and what it does for
other features. What Welcome installs goes through the one queue of
downloads, which the shell keeps (Setup.qml, Downloads.qml), as it keeps
notifications, since apps, extras, and Welcome all use it. It keeps its settings in its
own `~/.config/desktop/FEATURE.json`, through
[SettingsFile](quickshell/services/preferences/SettingsFile.qml), as the shell keeps its own.
[Features.qml](quickshell/services/arrangement/Features.qml) loads them, so the shell names no
feature; the assistant is the first
([packages/assistant](../assistant/README.md)).

A feature that needs another imports its module, `qs.OTHER`, and its spec
Requires that package; one that works without the other asks
`Features.provided(name)` and does without when it is null. A service with no
user interface of its own, such as the extras, is a module with no
`features/FEATURE.qml`. A new hook goes into `Feature.qml` only when a second
feature needs what the first asked for.

What a feature adds that would do nothing, a misspelled key, a group that is
not there, or a name that another already takes, the shell logs as
`Features: ` ([features.js](quickshell/services/arrangement/features.js)), and openQA checks that
the shell logs no QML errors and none of these.
## Not yet implemented

- The assistant reads no files' contents and no clipboard. Dictation needs
  Parakeet, an extra, downloaded from Welcome or Settings > Assistant
  (`extras/`); the OS image has sherpa-onnx.
- Settings has only what works: no first day of the week.
- Tabs cannot be dragged.
- Tile sizes last while the workspace keeps its layout, not across sessions.

## Planned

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
