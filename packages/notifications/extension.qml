// What notifications add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/notifications.qml,
// with their QML as the module qs.notifications beside it: the session's
// notification server, from the start; the bell on the bars, with its panel
// of notifications by app and the downloads; the banners; and Settings >
// Notifications.
pragma Translator: "notifications"
import QtQuick
import qs.clock
import qs.notifications
import qs.services

Extension {
    // The notification server starts with the shell, before anything sends.
    readonly property int sent: Notifications.all.length

    name: "notifications"
    api: 2
    items: ({
        notifications: { label: qsTr("Notifications"), component: button, panel: panel,
            icon: "M4 10V6.2a4 4 0 0 1 8 0V10l1.2 1.4H2.8zM6.6 12.4a1.5 1.5 0 0 0 2.8 0",
            // The bell's icon is narrow in its button: it stands closer.
            apart: -3, needed: Notifications.present,
            place: { bar: "system", align: "start", order: 20 } },
    })
    surfaces: [banners]
    shortcuts: ({ "notifications": screen => Shell.request("notifications", screen) })
    sections: [
        // Do Not Disturb, and how long it stays on, and each application that has sent a notification.
        { id: "notifications", name: qsTr("Notifications"), group: "desktop", after: "bars",
          icon: "M4 10V6.2a4 4 0 0 1 8 0V10l1.2 1.4H2.8zM6.6 12.4a1.5 1.5 0 0 0 2.8 0", rows: [
            { label: qsTr("Do Not Disturb"), kind: "toggle", on: NotificationsSettings.doNotDisturb,
              detail: !NotificationsSettings.doNotDisturb ? qsTr("Holds banners back, except critical ones; they stay in the notifications")
                  : NotificationsSettings.doNotDisturbUntil > 0 ? qsTr("On until %1").arg(Qt.formatTime(new Date(NotificationsSettings.doNotDisturbUntil), Time.timePattern))
                  : qsTr("On until turned off"),
              toggle: () => Notifications.setQuiet(NotificationsSettings.doNotDisturb ? "" : "Until turned off") },
            ...(NotificationsSettings.doNotDisturb ? [{ label: qsTr("Stays on"), detail: qsTr("Do Not Disturb turns off by itself after the time chosen"),
              kind: "choice", options: Notifications.quietChoices.map(c => [qsTranslate("notifications", c), c]),
              selected: NotificationsSettings.doNotDisturbUntil > 0 ? "" : "Until turned off",
              select: c => Notifications.setQuiet(c) }] : []),
            { label: qsTr("Bell"), detail: qsTr("On its bar always, or only while there are notifications or downloads, or Do Not Disturb is on"),
              kind: "choice", options: [[qsTr("Always"), "Always"], [qsTr("With notifications"), "With notifications"]], selected: NotificationsSettings.bell,
              select: o => NotificationsSettings.bell = o },
            ...(Notifications.apps.length ? Notifications.apps.map(a => ({ label: a.name, kind: "choice",
              detail: a.mode === "Off" ? qsTr("Its notifications are dropped")
                  : a.mode === "Center only" ? qsTr("No banners; kept in the notifications") : qsTr("Banners, and kept in the notifications"),
              options: Notifications.modes.map(m => [qsTranslate("notifications", m), m]), selected: a.mode, select: m => Notifications.setMode(a.key, m, a.name) }))
              : [{ label: qsTr("Apps"), detail: qsTr("Each app shows here once it has sent a notification"), kind: "info" }]),
        ] },
    ]

    property Component button: Component { NotificationsButton {} }
    property Component panel: Component { NotificationsPanel { name: "notifications" } }
    property Component banners: Component { NotificationBanners {} }
}
