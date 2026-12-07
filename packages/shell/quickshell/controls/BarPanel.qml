// A popover that a button on a bar opens (Popout.qml), in the demo's frame
// (PopoverFrame.qml), with its content in a column; with a `section`, a last
// row that opens it in Settings, where the rest of what the panel does is.
import QtQuick
import qs.controls
import qs.services

Popout {
    id: panel

    property real panelWidth: 262
    property alias padding: frame.padding
    default property alias items: column.data
    property alias spacing: column.spacing
    // The section of Settings with the rest, such as "sound"; not offered
    // on the lock screen.
    property string section
    readonly property bool more: section !== "" && !(Extensions.provided("lock")?.locked ?? false)

    PopoverFrame {
        id: frame

        Column {
            width: panel.panelWidth - 2 * frame.padding
            spacing: column.spacing

            Column {
                id: column
                width: parent.width
                spacing: 8
            }

            Rectangle {
                visible: panel.more
                width: parent.width
                height: 1
                color: Theme.veil(0.1)
            }
            Rectangle {
                visible: panel.more
                width: parent.width
                height: 30
                color: moreHover.hovered ? Theme.veil(0.07) : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("More in Settings")
                    color: Theme.inkSoft
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 10
                    gridWidth: 10
                    gridHeight: 10
                    strokeWidth: 1.4
                    color: Theme.inkFaint
                    strokes: "M3.5 2l3 3-3 3"
                    directional: true
                }
                Press {
                    name: qsTr("More in Settings")
                    onActivated: {
                        panel.dismissed();
                        Settings.open(panel.section);
                    }
                }
                HoverHandler {
                    id: moreHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
