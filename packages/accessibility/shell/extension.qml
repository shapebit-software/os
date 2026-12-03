// What accessibility adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/accessibility.qml,
// with its QML as the module qs.accessibility beside it: Settings >
// Accessibility, by what a person needs (seeing, hearing, typing, pointing);
// its quick switches on the system bar, hidden until the person shows them;
// the shortcuts; the on-screen keyboard, the flash, the dwell ring, and live
// captions on every screen; and, for the notifications, how long a banner stays and
// whether it flashes ("banner-time", "alert"); and its switches for the lock
// screen ("accessibility-switches").
import QtQuick
import qs.services
import qs.accessibility

Extension {
    id: extension

    readonly property var s: AccessibilitySettings

    name: "accessibility"
    api: 2
    items: ({
        accessibility: { label: "Accessibility", component: button, panel: panel,
            place: { bar: "system", align: "end", order: 45, hidden: true } },
    })
    shortcuts: ({
        "screen-reader": { run: () => Accessibility.toggleScreenReader(), whileLocked: true },
        "zoom": { run: () => Accessibility.toggleZoom(), whileLocked: true },
        "zoom-in": { run: () => Accessibility.zoomBy(1), whileLocked: true },
        "zoom-out": { run: () => Accessibility.zoomBy(-1), whileLocked: true },
        "keyboard": () => Accessibility.toggleKeyboard(),
    })
    provides: ({
        "banner-time": AccessibilitySettings.notificationTime * 1000,
        "alert": () => Accessibility.alert(),
        // The lock screen's accessibility menu (packages/lock): as the quick
        // switches, each { text, checked, run }.
        "accessibility-switches": [
            { text: "Screen reader", checked: AccessibilitySettings.screenReader, run: () => Accessibility.toggleScreenReader() },
            { text: "Zoom", checked: AccessibilitySettings.zoom, run: () => Accessibility.toggleZoom() },
            { text: "Increase contrast", checked: Settings.increaseContrast, run: () => Settings.increaseContrast = !Settings.increaseContrast },
            { text: "Reduce motion", checked: Settings.reduceMotion, run: () => Settings.reduceMotion = !Settings.reduceMotion },
        ],
    })
    surfaces: [flash, dwellRing, keyboard, captions]

    // A toggle row of a setting of this extension's, or of the shell's.
    function toggle(label: string, detail: string, on: bool, set: var): var {
        return { label, detail, kind: "toggle", on, toggle: () => set(!on) };
    }

    sections: [
        { id: "accessibility", name: "Accessibility", group: "personal", after: "language",
          icon: "M8 1.8a.9.9 0 1 0 0 1.8a.9.9 0 1 0 0-1.8zM3 5.2l5 1.1 5-1.1M8 6.3v3.2l-2.4 4.2M8 9.5l2.4 4.2", rows: [
            { label: "Seeing", kind: "heading" },
            toggle("Screen reader", "Reads aloud what is on the screen and what the keyboard reaches; Super+Alt+S",
                s.screenReader, v => s.screenReader = v),
            toggle("Zoom", "Magnifies around the pointer; Super+Alt+8, and Super+= or - for more or less",
                s.zoom, v => s.zoom = v),
            { label: "Zoom level", detail: `${s.zoomLevel} times`, kind: "slider",
              value: Accessibility.along(Accessibility.zoomLevels, s.zoomLevel), move: v => s.zoomLevel = Accessibility.between(Accessibility.zoomLevels, v) },
            { label: "Text size", detail: "The desktop's text and applications'", kind: "choice",
              options: Object.keys(Settings.textSizes), selected: Settings.textSize, select: o => Settings.textSize = o,
              changed: Settings.changed("textSize"), reset: () => Settings.resetKeys(["textSize"]) },
            { label: "Pointer size", kind: "choice", options: Object.keys(Accessibility.cursorSizes),
              selected: s.cursorSize, select: o => s.cursorSize = o },
            toggle("Increase contrast", "Text and lines stand out more, in the desktop and in applications",
                Settings.increaseContrast, v => Settings.increaseContrast = v),
            toggle("Reduce transparency", "Panels and bars are solid, so nothing shows through them",
                Settings.reduceTransparency, v => Settings.reduceTransparency = v),
            toggle("Reduce motion", "No animations; the wallpaper keeps still", Settings.reduceMotion, v => Settings.reduceMotion = v),
            { label: "Color filter", detail: "For color blindness, or to see the screen in shades of gray", kind: "select",
              options: Accessibility.filterNames.map(f => [f, f]), selected: s.colorFilter, select: f => s.colorFilter = f },

            { label: "Hearing", kind: "heading" },
            toggle("Mono audio", "Both ears hear the same", s.monoAudio, v => s.monoAudio = v),
            toggle("Flash the screen", "For a window's alert sound and a new notification", s.flashAlerts, v => s.flashAlerts = v),
            toggle("Live captions", "Captions of what the computer plays, made on this computer", s.liveCaptions, v => s.liveCaptions = v),
            { label: "Notifications stay", detail: "How long a notification shows before it goes to the list", kind: "choice",
              options: Accessibility.notificationTimes.map(t => [Accessibility.seconds(t), t]), selected: s.notificationTime, select: t => s.notificationTime = t },

            { label: "Typing", kind: "heading" },
            toggle("On-screen keyboard", "Type with the pointer or by touch; Super+K", s.onScreenKeyboard, v => s.onScreenKeyboard = v),
            toggle("Sticky keys", "Shift, Ctrl, Alt, or Super pressed once holds for the next key; twice, until pressed again",
                s.stickyKeys, v => s.stickyKeys = v),
            toggle("Slow keys", "A key counts only when held a moment, so a brushed key types nothing", s.slowKeys, v => s.slowKeys = v),
            ...(s.slowKeys ? [{ label: "Slow keys delay", detail: `${s.slowKeysDelay} ms`, kind: "slider",
              value: Accessibility.along(Accessibility.keyDelays, s.slowKeysDelay), move: v => s.slowKeysDelay = Accessibility.between(Accessibility.keyDelays, v) }] : []),
            toggle("Bounce keys", "A key pressed again right away counts once", s.bounceKeys, v => s.bounceKeys = v),
            ...(s.bounceKeys ? [{ label: "Bounce keys delay", detail: `${s.bounceKeysDelay} ms`, kind: "slider",
              value: Accessibility.along(Accessibility.keyDelays, s.bounceKeysDelay), move: v => s.bounceKeysDelay = Accessibility.between(Accessibility.keyDelays, v) }] : []),

            { label: "Pointing", kind: "heading" },
            toggle("Mouse keys", "The number pad moves the pointer; 5 clicks, + double-clicks, and /, *, - choose the button",
                s.mouseKeys, v => s.mouseKeys = v),
            toggle("Dwell click", "Resting the pointer clicks; move it to click again", s.dwellClick, v => s.dwellClick = v),
            ...(s.dwellClick ? [{ label: "Dwell time", detail: `${(s.dwellTime / 1000).toFixed(1)} s`, kind: "slider",
              value: Accessibility.along(Accessibility.dwellTimes, s.dwellTime), move: v => s.dwellTime = Accessibility.between(Accessibility.dwellTimes, v) }] : []),

            { label: "Shortcuts", kind: "heading" },
            toggle("Quick switches on the system bar", "Turn these on and off from the bar, as from the login and lock screens",
                !!Shell.find("accessibility")?.bar, v => v ? Shell.show("accessibility") : Shell.move("accessibility", "", "", -1)),
            { label: "Keyboard shortcuts", detail: "Every shortcut, as on the keyboard; also Super+/", value: "Show",
              open: () => { Settings.openOn = ""; Shortcuts.run("help"); } },
        ] },
    ]

    property Component button: Component { AccessibilityButton {} }
    property Component panel: Component { AccessibilityPanel { name: "accessibility" } }
    property Component flash: Component { Flash {} }
    property Component dwellRing: Component { DwellRing {} }
    property Component keyboard: Component { OnScreenKeyboard {} }
    property Component captions: Component { Captions {} }
}
