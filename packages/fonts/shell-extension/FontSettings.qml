// The person's fonts, kept in ~/.config/shapebit/fonts.json (SettingsFile.qml):
// a family for each role, or empty for the system's; applied as they load
// and as they change (Fonts.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.fonts

Singleton {
    property alias ui: adapter.ui
    property alias sansSerif: adapter.sansSerif
    property alias serif: adapter.serif
    property alias monospace: adapter.monospace

    function changed(key: string): bool {
        return file.changed(key);
    }
    function reset(key: string) {
        file.reset([key]);
    }

    SettingsFile {
        id: file
        name: "fonts"
        onLoaded: Fonts.apply()

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string ui
            property string sansSerif
            property string serif
            property string monospace

            onUiChanged: Fonts.apply()
            onSansSerifChanged: Fonts.apply()
            onSerifChanged: Fonts.apply()
            onMonospaceChanged: Fonts.apply()
        }
    }
}
