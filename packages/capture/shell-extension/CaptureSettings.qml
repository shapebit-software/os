pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Capture's settings, kept in ~/.config/shapebit/capture.json (SettingsFile.qml).
Singleton {
    // Whether a screenshot opens for markup before it is saved; whether
    // screen recordings take sound from the microphone, and show the camera
    // in a bubble; whether camera recordings take sound from the microphone;
    // whether voice and camera recordings skip their silences
    // (capture/skip-silence); and whether an application may share what
    // was picked again without asking (SharePicker.qml). Where screenshots
    // are saved: "Screenshots", a folder in Pictures, "Pictures", or
    // "Downloads"; and whether a saved one is also copied.
    property alias markup: adapter.markup
    property alias microphone: adapter.microphone
    property alias bubble: adapter.bubble
    property alias cameraMicrophone: adapter.cameraMicrophone
    property alias skipSilence: adapter.skipSilence
    property alias shareRemember: adapter.shareRemember
    property alias screenshotFolder: adapter.screenshotFolder
    property alias alsoCopy: adapter.alsoCopy

    SettingsFile {
        name: "capture"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property bool markup
            property bool microphone
            property bool bubble
            property bool cameraMicrophone
            property bool skipSilence
            property bool shareRemember
            property string screenshotFolder
            property bool alsoCopy
        }
    }
}
