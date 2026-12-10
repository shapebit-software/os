// The account's picture in Settings > Account, which opens its page: a
// control of a row (SettingsRow.qml), with open().
import QtQuick
import qs.account
import qs.controls
import qs.services

// An item, not the row itself: Press fills it, and a row positions only what
// does not.
Item {
    id: control

    property var row

    implicitWidth: items.width
    implicitHeight: items.height

    Row {
        id: items

        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: qsTr("Change")
            color: Theme.textBody
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }
        Avatar {
            width: 44
            height: 44
        }
    }

    Press {
        name: qsTr("Change picture")
        onActivated: control.row?.open()
    }
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
