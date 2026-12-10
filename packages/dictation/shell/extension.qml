// What dictation adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/dictation.qml, with its
// QML as the module qs.dictation beside it: its button on the bars and in the
// hot corner, its pill where there is no button, Tidy up's pill, its
// shortcuts (shortcuts.lua), and its sounds in Settings > Assistant > Voice &
// Dictation.
pragma Translator: "dictation"
import QtQuick
import qs.dictation
import qs.services

Extension {
    readonly property string icon: "M2 7v2M5 5v6M8 2.5v11M11 5v6M14 7v2"

    name: "dictation"
    api: 2
    rows: ({ "assistant-voice": [
        { label: qsTr("Dictation sounds"), detail: qsTr("A soft sound when dictation starts and stops"), kind: "toggle",
          on: DictationSettings.sounds, toggle: () => DictationSettings.sounds = !DictationSettings.sounds },
    ] })
    surfaces: [overlay, tidyPill]
    shortcuts: ({
        "dictate": () => Dictation.press(false),
        "dictate-copy": () => Dictation.press(true),
        "dictate-release": () => Dictation.release(),
        "tidy": () => Dictation.tidy(),
    })
    items: ({ dictation: { label: qsTr("Dictation"), icon: icon, component: barButton, tap: () => Dictation.toggle(false),
        place: { bar: "dock", align: "end", order: 20, size: "half" } } })

    property Component overlay: Component { DictationOverlay {} }
    property Component tidyPill: Component { TidyPill {} }
    property Component barButton: Component { DictationBarButton {} }
}
