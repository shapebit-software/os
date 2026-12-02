// What the devices add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/devices.qml, with
// their QML as the module qs.devices beside it: the battery and the
// display's brightness on the bars, only where the computer has them, each
// with its panel, the battery's percentage its option in Settings > Bars;
// Settings > Display, Mouse & Touchpad, and Power; and the power button.
pragma ComponentBehavior: Bound
import QtQuick
import qs.devices
import qs.services

Extension {
    id: devices

    // The display that Settings > Display changes: the one picked in the
    // arrangement, or else that of the screen Settings is open on.
    property string displayName
    readonly property var display: Displays.byName(displayName) ?? Displays.byName(Settings.openOn)
    readonly property var modes: display?.modes ?? []
    readonly property string size: display ? `${display.width}x${display.height}` : ""
    readonly property int rate: display?.rate ?? 0

    name: "devices"
    api: 2
    // The displays, whose primary one the shell shows a bar or an item on,
    // when its record says so.
    provides: ({ displays: Displays })
    items: ({
        brightness: { label: "Brightness", component: brightnessButton, panel: brightnessPanel,
            icon: Brightness.icon, needed: Brightness.available,
            place: { bar: "system", align: "end", order: 30 } },
        battery: { label: "Battery", component: batteryButton, panel: batteryPanel,
            icon: "M2.2 4.6h9.6a1 1 0 0 1 1 1v4.8a1 1 0 0 1-1 1H2.2a1 1 0 0 1-1-1V5.6a1 1 0 0 1 1-1zM14.4 6.6v2.8M3.6 7v2",
            needed: Battery.available,
            place: { bar: "system", align: "end", order: 60 },
            options: [
                { label: "Percentage", detail: "Inside the battery icon", kind: "choice",
                  options: ["Shown", "Hidden"], selected: DevicesSettings.batteryPercentage,
                  select: o => DevicesSettings.batteryPercentage = o },
            ] },
    })
    sections: [
        { id: "display", name: "Display", group: "devices", icon: "M1.8 2.6h12.4v8.4H1.8zM5.5 13.8h5M8 11v2.8", rows: [
            ...(Displays.all.length > 1 ? [{ label: "Arrangement", kind: "wide", control: arrangement,
              detail: "Drag the displays to where they stand; click one to change it below",
              selected: display?.name ?? "", select: n => devices.displayName = n }] : []),
            ...(Displays.arranged.length > 1 ? [{ label: "Primary display", kind: "select",
              detail: "Where the session starts, with its first workspace and the pointer",
              options: Displays.arranged.map(d => [d.label, d.name]), selected: Displays.primary,
              select: n => Displays.setPrimary(n) }] : []),
            // Mirrors are not in the arrangement; they are picked here.
            ...(Displays.all.length > 1 ? [{ label: "Display", kind: "select",
              detail: "The one the settings below change",
              options: Displays.all.map(d => [d.label, d.name]), selected: display?.name ?? "",
              select: n => devices.displayName = n }] : []),
            { label: "Resolution", detail: display?.label ?? "", kind: "select",
              options: [...new Set(modes.map(m => m.size))].map(s => [s.replace("x", " × "), s]),
              selected: size,
              select: s => Displays.setMode(display.name, `${s}@${Math.max(...modes.filter(m => m.size === s).map(m => m.rate))}`) },
            // Only the scales the display takes, which depend on its resolution.
            ...(display?.mirrorOf ? [] : [{ label: "Scale", detail: "Size of text and interface", kind: "choice",
              options: Displays.scalesOf(display).map(s => [Displays.percent(s), s]),
              selected: Displays.scalesOf(display).find(s => Math.abs(s - display.scale) < 0.005) ?? 1,
              select: s => Displays.setScale(display.name, s) }]),
            ...(display?.mirrorOf ? [] : [{ label: "Rotation", detail: "How the display stands", kind: "select",
              options: Displays.rotations, selected: display?.transform ?? 0,
              select: t => Displays.setRotation(display.name, t) }]),
            { label: "Refresh rate", detail: display?.label ?? "", kind: "select",
              options: [...new Set(modes.filter(m => m.size === size).map(m => m.rate))].map(r => [`${r} Hz`, r]),
              selected: rate, select: r => Displays.setMode(display.name, `${size}@${r}`) },
            // Settings goes along to the display mirrored, since its own
            // screen goes away.
            ...(Displays.all.length > 1 && display ? [{ label: "Mirror", kind: "select",
              detail: `Show on ${display.label} what another display shows`,
              options: [["Off", ""], ...Displays.arranged.filter(d => d.name !== display.name).map(d => [d.label, d.name])],
              selected: display.mirrorOf, select: n => {
                  const name = display.name;
                  Displays.setMirror(name, n);
                  if (n && Settings.openOn === name)
                      Settings.openOn = n;
              } }] : []),
        ] },
        // A computer without a touchpad has only a mouse, and its section says so.
        { id: "mouse", name: Pointer.touchpads.length ? "Mouse & Touchpad" : "Mouse", group: "devices", after: "display",
          icon: "M4.5 6a3.5 3.5 0 0 1 7 0v4a3.5 3.5 0 0 1-7 0zM8 2.5v3", rows: [
            { label: "Primary button", detail: "The button that clicks; the other opens menus", kind: "choice",
              options: ["Left", "Right"], selected: DevicesSettings.primaryButton,
              select: o => DevicesSettings.primaryButton = o },
            ...(Pointer.touchpads.length ? [
                { label: "Touchpad", kind: "heading" },
                { label: "While a mouse is plugged in", detail: "The touchpad stays on, or turns off until the mouse is gone",
                  kind: "choice", options: ["On", "Off"], selected: DevicesSettings.touchpadWithMouse ? "On" : "Off",
                  select: o => DevicesSettings.touchpadWithMouse = o === "On" },
                { label: "Tap to click", detail: "A tap on the touchpad clicks", kind: "toggle",
                  on: DevicesSettings.tapToClick, toggle: () => DevicesSettings.tapToClick = !DevicesSettings.tapToClick },
                { label: "Touchpad natural scrolling", detail: "The content moves with the fingers", kind: "toggle",
                  on: DevicesSettings.touchpadNaturalScroll, toggle: () => DevicesSettings.touchpadNaturalScroll = !DevicesSettings.touchpadNaturalScroll },
                { label: "Touchpad speed", detail: "How fast the pointer moves", kind: "slider",
                  value: (DevicesSettings.touchpadSpeed + 1) / 2, move: v => DevicesSettings.touchpadSpeed = Math.round((v * 2 - 1) * 20) / 20 },
                { label: "Mouse", kind: "heading" },
            ] : []),
            { label: "Mouse natural scrolling", detail: "The content moves with the wheel", kind: "toggle",
              on: DevicesSettings.mouseNaturalScroll, toggle: () => DevicesSettings.mouseNaturalScroll = !DevicesSettings.mouseNaturalScroll },
            { label: "Mouse speed", detail: "How fast the pointer moves", kind: "slider",
              value: (DevicesSettings.mouseSpeed + 1) / 2, move: v => DevicesSettings.mouseSpeed = Math.round((v * 2 - 1) * 20) / 20 },
        ] },
        // The lock screen adds when the screens turn off and the computer
        // suspends (packages/lock).
        { id: "power", name: "Power", group: "devices", after: "mouse",
          icon: "M8 2v5.5M4.6 4.2a5.2 5.2 0 1 0 6.8 0", rows: [
            { label: "Power mode", detail: Battery.profiles.find(p => p.profile === Battery.profile)?.detail ?? "", kind: "choice",
              options: Battery.profiles.map(p => [p.name, p.profile]), selected: Battery.profile,
              select: p => Battery.setProfile(p) },
            { label: "Power button", detail: DevicesSettings.powerButton === "System menu" ? "Shows the system menu; on the lock screen, suspends"
                  : DevicesSettings.powerButton === "Suspend" ? "Suspends the computer" : "Powers the computer off at once",
              kind: "choice", options: PowerButton.choices, selected: DevicesSettings.powerButton,
              select: o => DevicesSettings.powerButton = o },
            ...(Battery.limitable ? [{ label: "Limit charging", kind: "toggle",
              detail: "Stops charging at about 80%, so that the battery lasts more years",
              on: Battery.limited, toggle: () => Battery.setLimited(!Battery.limited) }] : []),
        ] },
    ]
    // The power button (shortcuts.lua), on the lock screen too.
    shortcuts: ({ "power-button": { whileLocked: true, run: screen => PowerButton.press(screen) } })

    // As Settings opens: the display of its screen again, and any mouse or
    // touchpad that came since.
    property Connections opening: Connections {
        target: Settings

        function onOpenOnChanged() {
            devices.displayName = "";
            if (Settings.openOn)
                Pointer.refresh();
        }
    }

    property Component batteryButton: Component { BatteryButton {} }
    property Component brightnessButton: Component { BrightnessButton {} }
    property Component batteryPanel: Component { BatteryPanel { name: "battery" } }
    property Component brightnessPanel: Component { BrightnessPanel { name: "brightness" } }
    property Component arrangement: Component {
        DisplayArrangement {
            property var row

            selected: row?.selected ?? ""
            onPicked: name => row?.select(name)
        }
    }
}
