// What the devices add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/devices.qml, with
// their QML as the module qs.devices beside it: the battery and the
// display's brightness on the bars, only where the computer has them, each
// with its panel, the battery's percentage its option in Settings > Bars;
// and Settings > Display and Mouse & Touchpad.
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
            ...(display?.mirrorOf ? [] : [{ label: "Scale", detail: "Size of text and interface", kind: "choice",
              options: ["100%", "125%", "150%", "200%"],
              selected: `${Math.round((display?.scale ?? 1) * 100)}%`,
              select: o => Displays.setScale(display.name, parseInt(o) / 100) }]),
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
            ...(Pointer.touchpads.length ? [
                { label: "Touchpad", kind: "heading" },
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
    ]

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
