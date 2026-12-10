// Settings > Accessibility's own settings, kept in
// ~/.config/shapebit/accessibility.json (SettingsFile.qml), which
// Accessibility.qml applies as they load and change. The shell keeps those
// that its own drawing follows: text size, contrast, transparency, and
// motion (Settings.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.accessibility

Singleton {
    // The screen reader, Orca (shapebit-screen-reader.service).
    property alias screenReader: adapter.screenReader
    // Zoom around the pointer, and how far, as accessibility.js's levels.
    property alias zoom: adapter.zoom
    property alias zoomLevel: adapter.zoomLevel
    // A name of accessibility.js's filters.
    property alias colorFilter: adapter.colorFilter
    // "Default", "Large", or "Larger" (accessibility.js's cursorSizes).
    property alias cursorSize: adapter.cursorSize
    // Sticky, slow, and bounce keys (keys/), the delays in milliseconds.
    property alias stickyKeys: adapter.stickyKeys
    property alias slowKeys: adapter.slowKeys
    property alias slowKeysDelay: adapter.slowKeysDelay
    property alias bounceKeys: adapter.bounceKeys
    property alias bounceKeysDelay: adapter.bounceKeysDelay
    // Mouse keys and dwell click (compositor/compositor.lua), the time in milliseconds.
    property alias mouseKeys: adapter.mouseKeys
    property alias dwellClick: adapter.dwellClick
    property alias dwellTime: adapter.dwellTime
    // The on-screen keyboard (OnScreenKeyboard.qml).
    property alias onScreenKeyboard: adapter.onScreenKeyboard
    // Both ears hear every channel (WirePlumber's node.features.audio.mono).
    property alias monoAudio: adapter.monoAudio
    // The screen flashes for a window's bell and a new notification.
    property alias flashAlerts: adapter.flashAlerts
    // How long notifications' banners stay, in seconds.
    property alias notificationTime: adapter.notificationTime
    // Captions of what the computer plays (Captions.qml).
    property alias liveCaptions: adapter.liveCaptions

    SettingsFile {
        name: "accessibility"
        onLoaded: Accessibility.apply()

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property bool screenReader
            property bool zoom
            property real zoomLevel
            property string colorFilter
            property string cursorSize
            property bool stickyKeys
            property bool slowKeys
            property int slowKeysDelay
            property bool bounceKeys
            property int bounceKeysDelay
            property bool mouseKeys
            property bool dwellClick
            property int dwellTime
            property bool onScreenKeyboard
            property bool monoAudio
            property bool flashAlerts
            property int notificationTime
            property bool liveCaptions
        }
    }
}
