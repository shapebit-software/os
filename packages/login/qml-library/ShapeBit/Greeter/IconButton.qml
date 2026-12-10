// A button that shows only an icon; reachable with Tab, pressed with Enter or Space.
import QtQuick

Rectangle {
    id: button

    property alias path: icon.path
    property alias iconSize: icon.size
    property color fill: "transparent"
    // What it does, for a screen reader.
    property string name
    default property alias content: icon.data

    signal clicked()

    implicitWidth: 30 * Style.unit
    implicitHeight: 30 * Style.unit
    color: fill.a > 0 ? (area.pressed ? Qt.darker(fill, 1.15) : area.containsMouse ? Qt.lighter(fill, 1.1) : fill)
        : area.containsMouse ? Style.hover : "transparent"
    border.color: activeFocus ? Style.text : "transparent"
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Icon {
        id: icon
        anchors.centerIn: parent
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
