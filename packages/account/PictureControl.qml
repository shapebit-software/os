// The account's picture in Settings > Account, which opens its page: a
// control of a row (SettingsRow.qml), with open().
import QtQuick
import qs.account
import qs.controls
import qs.services

Row {
    id: control

    property var row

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

    Press {
        name: qsTr("Change picture")
        onActivated: control.row?.open()
    }
    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
