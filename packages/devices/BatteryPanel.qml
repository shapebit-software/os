// The battery's panel (Battery.qml): the charge and how long it lasts or
// until it is full, then the power profiles to choose from, the chosen one
// lit.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.devices

BarPanel {
    id: panel

    panelWidth: 240

    Row {
        // As the profiles' names: from their start.
        anchors.left: parent.left
        anchors.leftMargin: 12
        spacing: 8
        bottomPadding: 2

        Text {
            id: charge
            text: qsTr("%1%").arg(Battery.percent)
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.fontSize(20); weight: Font.DemiBold }
        }
        Text {
            anchors.baseline: charge.baseline
            text: Battery.timeText
            color: Theme.inkSoft
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
    }

    Column {
        width: parent.width
        spacing: 4

        Repeater {
            model: Battery.profiles

            Rectangle {
                id: option

                required property var modelData
                readonly property bool chosen: Battery.profile === modelData.profile

                width: parent.width
                height: 44
                color: chosen ? Theme.accentSoft : Theme.veil(optionHover.hovered ? 0.1 : 0.05)

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: option.modelData.name
                        color: Theme.ink
                        font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.Medium }
                    }
                    Text {
                        text: option.modelData.detail
                        color: Theme.inkFaint
                        font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                    }
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    visible: option.chosen
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.accent
                }

                Press {
                    name: option.modelData.name
                    onActivated: Battery.setProfile(option.modelData.profile)
                }
                HoverHandler {
                    id: optionHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
