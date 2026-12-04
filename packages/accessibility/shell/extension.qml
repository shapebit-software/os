// What accessibility adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/accessibility.qml,
// with its QML as the module qs.accessibility beside it: Settings >
// Accessibility, by what a person needs (seeing, hearing, typing, pointing);
// its quick switches on the system bar, hidden until the person shows them;
// the shortcuts; the on-screen keyboard, the flash, the dwell ring, and live
// captions on every screen; and, for the notifications, how long a banner stays and
// whether it flashes ("banner-time", "alert"); and its switches for the lock
// screen ("accessibility-switches").
pragma Translator: "accessibility"
import QtQuick
import qs.services
import qs.accessibility

Extension {
    id: extension

    readonly property var s: AccessibilitySettings

    name: "accessibility"
    api: 2
    items: ({
        accessibility: { label: qsTr("Accessibility"), component: button, panel: panel,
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
            { text: qsTr("Screen reader"), checked: AccessibilitySettings.screenReader, run: () => Accessibility.toggleScreenReader() },
            { text: qsTr("Zoom"), checked: AccessibilitySettings.zoom, run: () => Accessibility.toggleZoom() },
            { text: qsTr("Increase contrast"), checked: Settings.increaseContrast, run: () => Settings.increaseContrast = !Settings.increaseContrast },
            { text: qsTr("Reduce motion"), checked: Settings.reduceMotion, run: () => Settings.reduceMotion = !Settings.reduceMotion },
        ],
    })
    surfaces: [flash, dwellRing, keyboard, captions]

    // The sizes of text and of the pointer, as people read them.
    readonly property var sizes: ({ "Default": qsTr("Default"), "Large": qsTr("Large"), "Larger": qsTr("Larger") })

    // A toggle row of a setting of this extension's, or of the shell's.
    function toggle(label: string, detail: string, on: bool, set: var): var {
        return { label, detail, kind: "toggle", on, toggle: () => set(!on) };
    }

    sections: [
        { id: "accessibility", name: qsTr("Accessibility"), group: "personal", after: "language",
          icon: "M8 1.8a.9.9 0 1 0 0 1.8a.9.9 0 1 0 0-1.8zM3 5.2l5 1.1 5-1.1M8 6.3v3.2l-2.4 4.2M8 9.5l2.4 4.2", rows: [
            { label: qsTr("Seeing"), kind: "heading" },
            toggle(qsTr("Screen reader"), qsTr("Reads aloud what is on the screen and what the keyboard reaches; Super+Alt+S"),
                s.screenReader, v => s.screenReader = v),
            toggle(qsTr("Zoom"), qsTr("Magnifies around the pointer; Super+Alt+8, and Super+= or - for more or less"),
                s.zoom, v => s.zoom = v),
            { label: qsTr("Zoom level"), detail: qsTr("%1 times").arg(s.zoomLevel), kind: "slider",
              value: Accessibility.along(Accessibility.zoomLevels, s.zoomLevel), move: v => s.zoomLevel = Accessibility.between(Accessibility.zoomLevels, v) },
            { label: qsTr("Text size"), detail: qsTr("The desktop's text and applications'"), kind: "choice",
              options: Object.keys(Settings.textSizes).map(k => [sizes[k] ?? k, k]), selected: Settings.textSize, select: o => Settings.textSize = o,
              changed: Settings.changed("textSize"), reset: () => Settings.resetKeys(["textSize"]) },
            { label: qsTr("Pointer size"), kind: "choice", options: Object.keys(Accessibility.cursorSizes).map(k => [sizes[k] ?? k, k]),
              selected: s.cursorSize, select: o => s.cursorSize = o },
            toggle(qsTr("Increase contrast"), qsTr("Text and lines stand out more, in the desktop and in applications"),
                Settings.increaseContrast, v => Settings.increaseContrast = v),
            toggle(qsTr("Reduce transparency"), qsTr("Panels and bars are solid, so nothing shows through them"),
                Settings.reduceTransparency, v => Settings.reduceTransparency = v),
            toggle(qsTr("Reduce motion"), qsTr("No animations; the wallpaper keeps still"), Settings.reduceMotion, v => Settings.reduceMotion = v),
            { label: qsTr("Color filter"), detail: qsTr("For color blindness, or to see the screen in shades of gray"), kind: "select",
              options: Accessibility.filterNames.map(f => [qsTranslate("filters", f), f]), selected: s.colorFilter, select: f => s.colorFilter = f },

            { label: qsTr("Hearing"), kind: "heading" },
            toggle(qsTr("Mono audio"), qsTr("Both ears hear the same"), s.monoAudio, v => s.monoAudio = v),
            toggle(qsTr("Flash the screen"), qsTr("For a window's alert sound and a new notification"), s.flashAlerts, v => s.flashAlerts = v),
            toggle(qsTr("Live captions"), qsTr("Captions of what the computer plays, made on this computer"), s.liveCaptions, v => s.liveCaptions = v),
            { label: qsTr("Notifications stay"), detail: qsTr("How long a notification shows before it goes to the list"), kind: "choice",
              options: Accessibility.notificationTimes.map(t => [Accessibility.seconds(t), t]), selected: s.notificationTime, select: t => s.notificationTime = t },

            { label: qsTr("Typing"), kind: "heading" },
            toggle(qsTr("On-screen keyboard"), qsTr("Type with the pointer or by touch; Super+K"), s.onScreenKeyboard, v => s.onScreenKeyboard = v),
            toggle(qsTr("Sticky keys"), qsTr("Shift, Ctrl, Alt, or Super pressed once holds for the next key; twice, until pressed again"),
                s.stickyKeys, v => s.stickyKeys = v),
            toggle(qsTr("Slow keys"), qsTr("A key counts only when held a moment, so a brushed key types nothing"), s.slowKeys, v => s.slowKeys = v),
            ...(s.slowKeys ? [{ label: qsTr("Slow keys delay"), detail: qsTr("%1 ms").arg(s.slowKeysDelay), kind: "slider",
              value: Accessibility.along(Accessibility.keyDelays, s.slowKeysDelay), move: v => s.slowKeysDelay = Accessibility.between(Accessibility.keyDelays, v) }] : []),
            toggle(qsTr("Bounce keys"), qsTr("A key pressed again right away counts once"), s.bounceKeys, v => s.bounceKeys = v),
            ...(s.bounceKeys ? [{ label: qsTr("Bounce keys delay"), detail: qsTr("%1 ms").arg(s.bounceKeysDelay), kind: "slider",
              value: Accessibility.along(Accessibility.keyDelays, s.bounceKeysDelay), move: v => s.bounceKeysDelay = Accessibility.between(Accessibility.keyDelays, v) }] : []),

            { label: qsTr("Pointing"), kind: "heading" },
            toggle(qsTr("Mouse keys"), qsTr("The number pad moves the pointer; 5 clicks, + double-clicks, and /, *, - choose the button"),
                s.mouseKeys, v => s.mouseKeys = v),
            toggle(qsTr("Dwell click"), qsTr("Resting the pointer clicks; move it to click again"), s.dwellClick, v => s.dwellClick = v),
            ...(s.dwellClick ? [{ label: qsTr("Dwell time"), detail: qsTr("%1 s").arg((s.dwellTime / 1000).toFixed(1)), kind: "slider",
              value: Accessibility.along(Accessibility.dwellTimes, s.dwellTime), move: v => s.dwellTime = Accessibility.between(Accessibility.dwellTimes, v) }] : []),

            { label: qsTr("Shortcuts"), kind: "heading" },
            toggle(qsTr("Quick switches on the system bar"), qsTr("Turn these on and off from the bar, as from the login and lock screens"),
                !!Shell.find("accessibility")?.bar, v => v ? Shell.show("accessibility") : Shell.move("accessibility", "", "", -1)),
            { label: qsTr("Keyboard shortcuts"), detail: qsTr("Every shortcut, as on the keyboard; also Super+/"), value: qsTr("Show"),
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
