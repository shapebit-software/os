// The layout of new workspaces, kept in ~/.config/shapebit/windows.json
// (SettingsFile.qml), which the compositor applies (compositor/layouts.lua).
// The windows' corners, edges, and gaps are the shell's (Settings.qml), as
// its own tiles follow them.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: windows

    // The layout of new workspaces, by id (Layouts.qml).
    property alias defaultLayout: adapter.defaultLayout

    onDefaultLayoutChanged: Compositor.setDefaultLayout(defaultLayout)

    SettingsFile {
        name: "windows"
        legacy: "settings"
        onLoaded: Compositor.setDefaultLayout(windows.defaultLayout)

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string defaultLayout
        }
    }
}
