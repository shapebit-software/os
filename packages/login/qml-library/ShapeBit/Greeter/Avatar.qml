// A person's initials on a disc.
import QtQuick

Rectangle {
    property real size: 100 * Style.unit
    property alias initials: label.text

    width: size
    height: size
    radius: size / 2
    color: Style.accent
    border.color: Style.ring
    border.width: Math.max(1, size / 40)

    Text {
        id: label
        anchors.centerIn: parent
        color: Style.text
        font.family: Style.font
        font.pixelSize: parent.size * 0.34
        font.weight: Font.DemiBold
    }
}
