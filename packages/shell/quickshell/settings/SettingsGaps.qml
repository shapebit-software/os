// The space between windows, at the right of its row (SettingsRow.qml):
// its sizes, and for custom gaps a step smaller or larger.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services

Row {
    id: gaps

    // The row's { label, detail }.
    required property var setting
    // The gaps' sizes as shown, by their names in Settings.gapSizes.
    readonly property var words: ({ Tight: qsTr("Tight"), Normal: qsTr("Normal"), Wide: qsTr("Wide"), Custom: qsTr("Custom") })

    spacing: 10

    // Custom gaps: a step smaller or larger.
    Row {
        visible: Settings.gaps === "Custom"
        height: 30

        component Step: Rectangle {
            id: step

            property string strokes
            property string name
            signal clicked

            width: 26
            height: 26
            anchors.verticalCenter: parent.verticalCenter
            color: stepHover.hovered ? Theme.hover : "transparent"
            activeFocusOnTab: visible
            Accessible.role: Accessible.Button
            Accessible.name: name
            Accessible.onPressAction: clicked()
            Keys.onSpacePressed: clicked()
            Keys.onReturnPressed: clicked()

            FocusRing {}

            Icon {
                anchors.centerIn: parent
                height: 10
                gridWidth: 10
                gridHeight: 10
                strokeWidth: 1.4
                color: Theme.textBody
                strokes: step.strokes
            }
            TapHandler {
                onTapped: step.clicked()
            }
            HoverHandler {
                id: stepHover
                cursorShape: Qt.PointingHandCursor
            }
        }

        Step {
            name: qsTr("Smaller gaps")
            strokes: "M2 5h6"
            onClicked: Settings.gapPixels = Math.max(0, Settings.gapPixels - 2)
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("%1 px").arg(Settings.gapPixels)
            color: Theme.textStrong
            font { family: Theme.mono; pixelSize: Theme.fontSize(11) }
        }
        Step {
            name: qsTr("Larger gaps")
            strokes: "M2 5h6M5 2v6"
            onClicked: Settings.gapPixels = Math.min(32, Settings.gapPixels + 2)
        }
    }
    SettingsChoice {
        anchors.verticalCenter: parent.verticalCenter
        options: [...Object.keys(Settings.gapSizes), "Custom"].map(k => [gaps.words[k] ?? k, k])
        selected: Settings.gaps
        name: gaps.setting.label ?? ""
        Accessible.description: gaps.setting.detail ?? ""
        onPicked: value => Settings.gaps = value
    }
}
