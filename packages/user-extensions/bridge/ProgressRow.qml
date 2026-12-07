// A progress row of a user extension (userextensions.js): a bar from 0 to
// 1, a wide control of a row (SettingsRow.qml).
import QtQuick
import qs.services

Item {
    id: progress

    property var row

    implicitHeight: 8

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.lineSoft
    }
    Rectangle {
        // From the start: the right in a language written right to left.
        anchors.left: parent.left
        width: parent.width * Math.max(0, Math.min(1, progress.row?.data?.value ?? 0))
        height: parent.height
        radius: height / 2
        color: Theme.accent
    }
}
