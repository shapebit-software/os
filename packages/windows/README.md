# Windows

The compositor, [Hyprland](https://hypr.land), configured as ShapeBit's, and
what the shell shows of its windows and workspaces: the package
`shapebit-windows`.

[compositor](compositor/) is its configuration: the layouts, the
workspaces, and the keyboard shortcuts; [session](session/) starts it
through UWSM. [workspaces](shell-extension/) is its QML, the module `qs.windows`
and a shell extension ([extension.qml](shell-extension/extension.qml)): the
workspaces' maps on the dock, the tabs of the Tabs and Accordion layouts, the
handles that resize tiles, the window switcher, the way out of full screen,
the layout and window menus, and Settings > Windows.

With the pointer, windows move only on the maps: drag a window's cell onto
another cell or map; double-click it for full screen (Super+F), which covers
the bars and ends from the button in the top right corner; right-click it to
close it (Super+Q).

The keyboard shortcuts are in [shortcuts.lua](compositor/shortcuts.lua), and
an extension's in its own `shortcuts.lua`, which the compositor loads from
`shortcuts.d`, each with a description; Super+/ shows them on a keyboard.
Super moves the focus and, with Shift, the window: the arrows to the tile or
screen beside, Alt with the arrows to the workspace before or after, and the
numbers to a workspace by its place. Alt+Tab opens the window switcher,
Super+W the window menu, Super+A Apps, and Super alone the assistant: a tap
opens it, and held, it listens.

Unlike the demo, the desktop has no Overview: workspaces come and go with
their windows. The session starts with one; dropping a window or an
application on the "+" that the strip shows while dragging makes another, up
to eight; a workspace goes away once it has no windows.

## Not yet implemented

- Tabs cannot be dragged.
- Tile sizes last while the workspace keeps its layout, not across sessions.
