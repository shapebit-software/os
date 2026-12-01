// When the computer locks and the screens turn off while it is idle, kept in
// ~/.config/desktop/lock.json (SettingsFile.qml), which hypridle carries
// out (Idle.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    // When to lock after the computer has been idle: "1 min", "5 min", or
    // "Never"; lockAfter is that in seconds, 0 for never.
    property alias autolock: adapter.autolock
    readonly property var lockTimes: ({ "1 min": 60, "5 min": 300, "Never": 0 })
    readonly property int lockAfter: lockTimes[autolock] ?? 300
    // When to turn the screens off after the computer has been idle: "2 min",
    // "10 min", or "Never"; screenOffAfter is that in seconds, 0 for never.
    property alias screenOff: adapter.screenOff
    readonly property var screenOffTimes: ({ "2 min": 120, "10 min": 600, "Never": 0 })
    readonly property int screenOffAfter: screenOffTimes[screenOff] ?? 600

    SettingsFile {
        name: "lock"
        legacy: "settings"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string autolock
            property string screenOff
        }
    }
}
