// Whether Welcome has been finished or skipped, and whether it last closed
// without having been online, so without its browser and apps, kept in
// ~/.config/shapebit/welcome.json (SettingsFile.qml); and the screen it is
// open on. Until it is done, it opens with the session.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services

Singleton {
    id: welcome

    property alias welcomed: adapter.welcomed
    // The first time online after, a notification offers the browser and
    // apps (SetupReminder.qml).
    property alias setupPending: adapter.setupPending
    // The screen Welcome is open on, by name, or "".
    property string welcomeOn

    // Opens Welcome on a screen, or the focused one, where the session
    // starts.
    function open(screen: string) {
        welcomeOn = screen || (Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "");
    }

    SettingsFile {
        name: "welcome"
        legacy: "settings"
        onLoaded: {
            if (!welcome.welcomed)
                welcome.open("");
        }

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property bool welcomed
            property bool setupPending
        }
    }
}
