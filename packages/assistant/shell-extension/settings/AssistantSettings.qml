pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// The assistant's settings in the desktop, kept in
// ~/.config/shapebit/assistant.json (SettingsFile.qml); its service keeps its
// own, such as the model, in ~/.config/assistant/settings.json.
Singleton {
    // The way it was last opened, "bubbles" or "panel"; whether its panel is
    // docked beside the windows, and how wide, in pixels; whether the right
    // edge of the screen opens the panel; whether a soft sound says a
    // spoken request was taken; and what Super alone does: "Assistant",
    // "Apps", or "Nothing" (assistant.js, superAction).
    property alias last: adapter.last
    property alias docked: adapter.docked
    property alias width: adapter.width
    property alias edge: adapter.edge
    property alias sounds: adapter.sounds
    property alias superKey: adapter.superKey

    SettingsFile {
        name: "assistant"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string last
            property bool docked
            property int width
            property bool edge
            property bool sounds
            property string superKey
        }
    }
}
