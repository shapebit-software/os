import QtQuick
import qs.services

// What an extension adds to the shell, which its package installs in extensions/
// of the shell's folder as NAME.qml (Extensions.qml), with its own QML as the
// module qs.NAME, beside the shell's. The shell names no extension: it shows
// what each one adds.
QtObject {
    // The extension's name: its package's folder.
    property string name
    // The version of this API it is written for, which must be the shell's
    // (Extensions.api); the shell leaves out one that is not.
    property int api
    // Settings' sections, as SettingsWindow.qml's, each with where it goes in
    // the sidebar: { id, name, icon, rows, group, before, after }, `group` the
    // name of one of its groups ("personal", "desktop", "devices", "system");
    // a section
    // with a page of its own has `component`, its rows only for the search,
    // and with `wide`, more room.
    property var sections: []
    // Settings' pages: { id: { title, section, rows } }, or a page of its own,
    // { id: { title, section, component } }.
    property var pages: ({})
    // Rows it adds to the shell's sections and pages, or another extension's,
    // after their own: { id: [rows] }, rows as a section's.
    property var rows: ({})
    // What it shows on every screen: each a window, made for each screen as
    // Variants makes them (modelData, the screen).
    property list<Component> surfaces
    // Its panels that no item opens, such as the window menu, made for each
    // screen as the items' are (Panels.qml); each opens by its name
    // (Shell.toggle).
    property list<Component> panels
    // The keyboard shortcuts it answers (Shortcuts.qml): { name: function },
    // the function given the focused screen's name, or { name: { run,
    // whileLocked } } for one that works on the lock screen too, such as the
    // volume; its package binds them in the compositor's shortcuts.d
    // (windows/compositor/shortcuts.lua, shortcuts.load).
    property var shortcuts: ({})
    // Its items for the bars (ShellItem.qml), by id: { id: { label, icon,
    // component, panel, tap, place, kind, needed, apart, sample, options,
    // keepsOpen, required } }. The
    // component's root is a BarItem, which the shell makes with the item's
    // bar, half, and size; `panel` is the panel it opens by its id, made for
    // each screen (Panels.qml) with the screen and its name, screenName;
    // `tap`, (screen, rect) => ..., what it does from the hot corner, where it
    // goes instead of its bar with Settings.quickActions "Hot corner".
    // `place` is where it goes until the person moves it, a record as bars.js
    // has them: { bar, align, order, size }, such as { bar: "dock", align:
    // "end", order: 20, size: "half" }. `kind` is "button", which can be half
    // size, or "widget"; `needed`, false while there is nothing to show, such
    // as the battery without one; `apart`, how far it stands from a widget
    // before it on a band, 8 px unless set; `sample`, what Settings > Shell's
    // layout shows for it without an icon, a text or a Component; `options`,
    // its own rows, as Settings' (SettingsRow.qml), which Settings > Shell
    // shows when it is selected, after those every item has; `keepsOpen`, whether its panel
    // stays open for a click on a bar off any item; and a `required` one
    // cannot be hidden.
    property var items: ({})
    // What it is doing now, as { kind, ... }, which others find by its kind
    // (Extensions.doing): the hot corner shows { kind: "recording", elapsed,
    // stop }, the time, which a click stops, and { kind: "voice", listening,
    // writing, level }, what the microphone hears, as its button on a bar
    // would.
    property var activity: []
    // Whether banners wait, as while the screen is shared.
    property bool quiet
    // What it does for other extensions that work without it: { name: value },
    // such as a function or a service; another asks Extensions.provided(name),
    // and does without when it is null. The shell needs "lock", the lock
    // screen, with `locked` and `lock()`, and "settings-entry", the way into
    // Settings on a bar, and says when nothing provides one (Extensions.required).
    // An extension that needs another imports its module, qs.OTHER, and Requires
    // its package instead.
    property var provides: ({})
    // Its steps of Welcome (Welcome.qml), in the order of their `order`
    // such as network 0, browser 10, apps 20, extras 30: [{ id, order, title, text,
    // component, choices, reset, online, shown, waiting }]. `choices` is what it chose
    // for the install step, as Setup.qml keeps them; `reset()` chooses again
    // from the start; a step with `online` shows only once Welcome has seen
    // the internet, one with `shown` false not at all, and Welcome waits
    // while one is `waiting`, such as for what it offers.
    property var welcome: []
    // The portal requests it answers (Portal.qml), by the portal's name:
    // { name: handler }, each with ask(socket, request) and dropped(socket).
    property var portals: ({})

    // A click on a bar off any of its buttons (ShellBar.qml).
    signal clickedOff
}
