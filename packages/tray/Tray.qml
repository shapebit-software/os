// The applications running in the background that show an icon for it
// (StatusNotifierItem, which Quickshell watches for): their icons stand on a
// bar (TrayIcons.qml), side by side or stacked, as the person chooses in
// Settings > Shell, kept in ~/.config/desktop/tray.json (SettingsFile.qml),
// and each one's menu opens as a panel (TrayMenu.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import "tray.js" as Logic
import qs.services

Singleton {
    // The icons to show, in the order their applications started.
    readonly property var items: Logic.shown(SystemTray.items.values, Status.Passive)
    // How the icons stand on their bar: "Side by side", or "Stacked", one
    // over the other until the pointer is on them.
    property alias icons: adapter.icons
    readonly property bool stacked: icons === "Stacked"
    // The application whose menu the "tray" panel shows.
    property SystemTrayItem menuOf

    function needsAttention(item: SystemTrayItem): bool {
        return item.status === Status.NeedsAttention;
    }

    SettingsFile {
        name: "tray"
        legacy: "settings"
        // Its earlier name, in the shell's settings.
        migrate: changes => {
            if (changes.trayIcons !== undefined && changes.icons === undefined)
                changes.icons = changes.trayIcons;
            delete changes.trayIcons;
            return changes;
        }

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string icons
        }
    }
}
