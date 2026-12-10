// The settings of the displays, the mice and touchpads, and the battery's
// icon, kept in ~/.config/shapebit/devices.json (SettingsFile.qml), applied to
// the compositor as they load (Displays.qml, Pointer.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.devices
import qs.services

Singleton {
    // Mice and touchpads (Pointer.qml): the primary button, "Left" or
    // "Right"; whether a tap on the touchpad clicks, whether scrolling moves
    // the content with the fingers on the touchpad and with the wheel on a
    // mouse, and how fast each moves the pointer, from -1 to 1, 0 as libinput
    // sets it; and whether a touchpad stays on while a mouse is plugged in.
    property alias primaryButton: adapter.primaryButton
    property alias tapToClick: adapter.tapToClick
    property alias touchpadNaturalScroll: adapter.touchpadNaturalScroll
    property alias touchpadSpeed: adapter.touchpadSpeed
    property alias mouseNaturalScroll: adapter.mouseNaturalScroll
    property alias mouseSpeed: adapter.mouseSpeed
    property alias touchpadWithMouse: adapter.touchpadWithMouse
    // The displays by output name (Displays.qml): scales and modes, such as
    // { "eDP-1": 1.25 } and { "eDP-1": "2560x1600@120" }; positions, such as
    // { "HDMI-A-1": "1920x0" }; the display each one mirrors, such as
    // { "HDMI-A-1": "eDP-1" }; and how each stands, by the compositor's
    // transform, such as { "HDMI-A-1": 1 }. What is not listed is set automatically. The
    // primary display, by name; empty for the first.
    property alias scales: adapter.scales
    property alias modes: adapter.modes
    property alias positions: adapter.positions
    property alias mirrors: adapter.mirrors
    property alias rotations: adapter.rotations
    property alias primary: adapter.primary
    // Whether the battery's percentage shows inside its icon on the bar:
    // "Shown" or "Hidden".
    property alias batteryPercentage: adapter.batteryPercentage
    // What the power button does (PowerButton.qml).
    property alias powerButton: adapter.powerButton

    SettingsFile {
        name: "devices"
        legacy: "settings"
        onLoaded: {
            Pointer.apply();
            Displays.apply();
        }

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string primaryButton
            property bool tapToClick
            property bool touchpadNaturalScroll
            property real touchpadSpeed
            property bool mouseNaturalScroll
            property real mouseSpeed
            property bool touchpadWithMouse
            property var scales
            property var modes
            property var positions
            property var mirrors
            property var rotations
            property string primary
            property string batteryPercentage
            property string powerButton
        }
    }
}
