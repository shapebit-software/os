// What the keyboard shortcuts ask of the shell (compositor/shortcuts.lua), on
// the focused screen: Settings, the list of shortcuts (ShortcutsWindow.qml),
// the keyboard on the bars (Shell.focusBars),
// and those extensions answer (Extensions.qml), such as the sound's and the
// window switcher's. While the screen is locked (what the extension that
// provides "lock" says), only those an extension marks whileLocked work,
// such as the sound and media keys.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

Singleton {
    id: shortcuts

    // Every shortcut, from the compositor: { mods: ["Super", "Ctrl", "Alt",
    // "Shift"], key, code, description }, with the key's name or its code.
    property var all: []
    // The screen the list of shortcuts is open on, by name.
    property string listOn

    readonly property string focused: Hyprland.focusedMonitor?.name ?? ""
    readonly property ShellScreen screen: Quickshell.screens.find(s => s.name === focused) ?? null

    function run(name: string) {
        // An extension's, { run, whileLocked }, guarded (extensions.js).
        const answer = Extensions.shortcuts[name];
        const locked = Extensions.provided("lock")?.locked ?? false;
        if (answer && (answer.whileLocked || !locked && screen)) {
            answer.run(focused);
            return;
        }
        if (locked || !screen)
            return;
        switch (name) {
        case "settings":
            if (Settings.openOn === focused)
                Settings.openOn = "";
            else
                Settings.open(focused, Settings.section);
            break;
        case "bars":
            Shell.focusBars(focused);
            break;
        case "help":
            listOn = listOn === focused ? "" : focused;
            if (listOn)
                Compositor.dispatch("function() shortcuts.report() end");
            break;
        }
    }

    Connections {
        target: Compositor

        function onShortcut(name: string) {
            shortcuts.run(name);
        }
    }

    // The keys as the compositor binds them, such as "SUPER + SHIFT + code:10".
    Connections {
        target: Compositor

        function onShortcutList(list: string) {
            const mods = { SUPER: "Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift" };
            shortcuts.all = list.split(";").map(entry => {
                const [keys, description] = entry.split("|");
                const parts = keys.split("+").map(p => p.trim());
                const key = parts.pop();
                return {
                    mods: ["Super", "Ctrl", "Alt", "Shift"].filter(m => parts.some(p => mods[p] === m)),
                    key: key.startsWith("code:") ? "" : key,
                    code: key.startsWith("code:") ? Number(key.slice(5)) : 0,
                    description,
                };
            });
        }
    }
}
