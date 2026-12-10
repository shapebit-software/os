pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Dictation's settings, kept in ~/.config/shapebit/dictation.json
// (SettingsFile.qml): whether a soft sound says it starts and stops; and
// whether the speech model, which the assistant's voice uses too, loads
// "ready", at sign-in, or "used", with the first recording, freed after
// speechModelMinutes unused (speech/engine/speech-engine reads both).
Singleton {
    property alias sounds: adapter.sounds
    property alias speechModel: adapter.speechModel
    property alias speechModelMinutes: adapter.speechModelMinutes

    SettingsFile {
        name: "dictation"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property bool sounds
            property string speechModel
            property int speechModelMinutes
        }
    }
}
