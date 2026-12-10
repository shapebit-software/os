// How notifications behave, kept in ~/.config/shapebit/notifications.json
// (SettingsFile.qml): Do Not Disturb, which holds banners back, except
// critical ones, and when it ends by itself; when the bell shows; and what
// each application's notifications do (Notifications.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    // Do Not Disturb, and when it ends by itself, in milliseconds since the
    // epoch, 0 for never.
    property alias doNotDisturb: adapter.doNotDisturb
    property alias doNotDisturbUntil: adapter.doNotDisturbUntil
    // When the bell shows on its bar: "Always", or "With notifications",
    // only while there is anything for it to show (Notifications.present).
    property alias bell: adapter.bell
    // What each application's notifications do, for those that have sent
    // one: { key: { name, mode } } (notifications.js).
    property alias notificationApps: adapter.notificationApps

    SettingsFile {
        name: "notifications"
        legacy: "settings"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property bool doNotDisturb
            property real doNotDisturbUntil
            property string bell
            property var notificationApps
        }
    }
}
