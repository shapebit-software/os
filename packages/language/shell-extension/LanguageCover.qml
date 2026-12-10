// While the shell reloads for a language written the other way
// (Locales.switching), a cover over each screen: the splash's night, a
// spinner, and the language's name in its own words, so that no half-made
// shell shows. It fades in before the reload and out once the new shell has
// settled.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.controls
import qs.services
import qs.language

PanelWindow {
    id: cover

    required property ShellScreen modelData
    readonly property bool covering: Locales.switching !== ""

    screen: modelData
    visible: covering || veil.opacity > 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "language-cover"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"

    Rectangle {
        id: veil

        anchors.fill: parent
        color: Theme.night
        opacity: cover.covering ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.duration(150) }
        }

        Column {
            anchors.centerIn: parent
            spacing: 18

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                height: 28
                strokeWidth: 1.6
                color: Theme.textOnDark
                strokes: "M8 1.5a6.5 6.5 0 0 1 6.5 6.5"

                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: Theme.duration(900)
                    loops: Animation.Infinite
                    running: cover.visible
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Locales.languageName(Locales.switching)
                color: Theme.textOnDark
                font { family: Theme.font; pixelSize: Theme.fontSize(15) }
            }
        }
    }
}
