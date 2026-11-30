// What dictation adds to the shell (packages/shell/quickshell/services/arrangement/Feature.qml),
// which its package installs as the shell's features/dictation.qml, with its
// QML as the module qs.dictation beside it: its button on the bars and in the
// hot corner, its pill where there is no button, Tidy up's pill, its
// shortcuts (shortcuts.lua), and its sounds in Settings > Shell.
import QtQuick
import qs.dictation
import qs.services

Feature {
    readonly property string icon: "M2 7v2M5 5v6M8 2.5v11M11 5v6M14 7v2"

    name: "dictation"
    rows: ({ shell: [
        { label: "Dictation sounds", detail: "A soft sound when dictation starts and stops", kind: "toggle",
          on: DictationSettings.sounds, toggle: () => DictationSettings.sounds = !DictationSettings.sounds },
    ] })
    surfaces: [overlay, tidyPill]
    shortcuts: ({
        "dictate": () => Dictation.press(false),
        "dictate-copy": () => Dictation.press(true),
        "dictate-release": () => Dictation.release(),
        "tidy": () => Dictation.tidy(),
    })
    items: ({ dictation: { label: "Dictation", icon: icon, component: barButton } })
    // In the hot corner too, unless hidden in Settings > Shell.
    actions: Settings.hiddenItems.includes("dictation") ? [] : [{ name: "dictation", icon: icon, order: 1, tap: () => Dictation.toggle(false) }]

    property Component overlay: Component { DictationOverlay {} }
    property Component tidyPill: Component { TidyPill {} }
    property Component barButton: Component { DictationBarButton {} }
}
