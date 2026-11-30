pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Dictation's settings, kept in ~/.config/desktop/dictation.json
// (SettingsFile.qml): whether a soft sound says it starts and stops; and
// whether the speech model, which the assistant's voice uses too, loads
// "ready", at sign-in, or "used", with the first recording, freed after
// speechModelMinutes unused (recognition/dictate-engine reads both).
Singleton {
    property alias sounds: adapter.sounds
    property alias speechModel: adapter.speechModel
    property alias speechModelMinutes: adapter.speechModelMinutes

    SettingsFile {
        name: "dictation"

        // Quickshell does not declare the adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property bool sounds: false
            property string speechModel: "used"
            property int speechModelMinutes: 10
        }
    }
}
