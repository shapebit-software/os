// Accessibility's quick switches, as on the login and lock screens: the
// screen reader, zoom, the on-screen keyboard, larger text, more contrast,
// and less motion, each a row with its switch; then the rest, in Settings.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.accessibility

BarPanel {
    id: panel

    readonly property var s: AccessibilitySettings
    readonly property var switches: [
        [qsTr("Screen reader"), s.screenReader, v => s.screenReader = v],
        [qsTr("Zoom"), s.zoom, v => s.zoom = v],
        [qsTr("On-screen keyboard"), s.onScreenKeyboard, v => s.onScreenKeyboard = v],
        [qsTr("Large text"), Settings.textSize !== "Default", v => Settings.textSize = v ? "Large" : "Default"],
        [qsTr("Increase contrast"), Settings.increaseContrast, v => Settings.increaseContrast = v],
        [qsTr("Reduce motion"), Settings.reduceMotion, v => Settings.reduceMotion = v],
    ]

    panelWidth: 248
    padding: 8
    spacing: 2

    Repeater {
        model: panel.switches.length

        Rectangle {
            id: row

            required property int index
            readonly property var entry: panel.switches[index]

            width: panel.panelWidth - 2 * panel.padding
            height: 38
            color: rowHover.hovered ? Theme.veil(0.07) : "transparent"

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: row.entry[0]
                color: Theme.ink
                font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
            }
            Switch {
                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                on: row.entry[1]
                name: row.entry[0]
                onToggled: row.entry[2](!row.entry[1])
            }
            HoverHandler {
                id: rowHover
            }
        }
    }

    Text {
        anchors.left: parent.left
        anchors.leftMargin: 10
        topPadding: 6
        bottomPadding: 4
        text: qsTr("Accessibility settings")
        color: Theme.accentText
        font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }

        Press {
            name: qsTr("Accessibility settings")
            onActivated: Settings.open(panel.screenName, "accessibility")
        }
    }
}
