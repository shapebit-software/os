// A list row of a user extension (userextensions.js): its entries, each with
// its icon, label, and detail, which a click picks: a wide control of a row
// (SettingsRow.qml).
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.controls
import qs.services

Column {
    id: list

    property var row

    spacing: 2

    Repeater {
        model: list.row?.data?.entries ?? []

        Rectangle {
            id: entry

            required property var modelData

            width: list.width
            height: 36
            color: hover.hovered ? Theme.hover : "transparent"

            Image {
                id: icon
                anchors.left: parent.left
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                visible: entry.modelData.icon !== ""
                width: 18
                height: 18
                source: !entry.modelData.icon ? "" : entry.modelData.icon.startsWith("file://") ? entry.modelData.icon
                    : Quickshell.iconPath(entry.modelData.icon, true)
            }
            Column {
                anchors.left: parent.left
                anchors.leftMargin: icon.visible ? 32 : 6
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - anchors.leftMargin - 6

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: entry.modelData.label
                    color: Theme.textStrong
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    elide: Text.ElideRight
                    text: entry.modelData.detail
                    color: Theme.textMuted
                    font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                }
            }
            Press {
                name: entry.modelData.label ?? ""
                onActivated: list.row?.pick(entry.modelData.id)
            }
            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }
        }
    }
}
