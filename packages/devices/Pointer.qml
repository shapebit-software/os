// The mice and touchpads, and their settings (DevicesSettings.qml) applied to the
// compositor when they load and when they change (pointer.js): the primary
// button, tap to click and natural scrolling on touchpads, natural scrolling
// on mice, and the speed of each, the touchpads' set on each touchpad, since
// one speed applies to all the rest; and touchpads off while a mouse is
// plugged in, if the person says so. They are looked for again whenever an
// input device comes or goes.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.devices
import "pointer.js" as Logic

Singleton {
    id: pointer

    // The touchpads' and the mice's names, as the compositor knows them.
    property list<string> touchpads
    property list<string> mice
    // The settings in the compositor's terms, so that a change applies them.
    readonly property string config: Logic.config({
        primaryButton: DevicesSettings.primaryButton,
        mouseSpeed: DevicesSettings.mouseSpeed,
        mouseNaturalScroll: DevicesSettings.mouseNaturalScroll,
        tapToClick: DevicesSettings.tapToClick,
        touchpadNaturalScroll: DevicesSettings.touchpadNaturalScroll,
    })
    readonly property string devices: Logic.devices(touchpads, mice, DevicesSettings.touchpadSpeed,
        DevicesSettings.touchpadWithMouse, text => Compositor.quote(text))

    // Looks for mice and touchpads again, as when Settings opens.
    function refresh() {
        list.running = true;
    }

    // As the settings load (DevicesSettings.qml), and then on every change.
    function apply() {
        Compositor.dispatch(config);
        applyDevices();
    }

    function applyDevices() {
        if (devices)
            Compositor.dispatch(`function() ${devices} end`);
    }

    onConfigChanged: Compositor.dispatch(config)
    onDevicesChanged: applyDevices()

    Process {
        id: list

        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const names = (JSON.parse(text).mice ?? []).map(m => m.name);
                const pads = Logic.touchpads(names), mice = Logic.mice(names);
                if (pads.join() !== pointer.touchpads.join())
                    pointer.touchpads = pads;
                if (mice.join() !== pointer.mice.join())
                    pointer.mice = mice;
            }
        }
    }

    // An input device came or went, as udev says, a moment after the
    // compositor has it.
    Process {
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=input"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                if (/^UDEV\s.*\s(add|remove)\s/.test(line))
                    plugged.restart();
            }
        }
    }
    Timer {
        id: plugged

        interval: 500
        onTriggered: pointer.refresh()
    }
}
