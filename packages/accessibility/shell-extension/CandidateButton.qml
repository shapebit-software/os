// A candidate in the on-screen keyboard's strip (OnScreenKeyboard.qml), or
// its arrows: a button, so that a touch, a dwell click, or the screen reader
// picks it.
import QtQuick
import qs.controls
import qs.services

Rectangle {
    id: button

    property alias text: label.text
    // What a screen reader says: the candidate itself unless named.
    property string name: text

    signal activated

    width: Math.max(height, label.implicitWidth + 20)
    height: parent?.height ?? 40
    radius: Theme.rounded ? 6 : 0
    color: hover.hovered ? Theme.hoverStrong : Theme.surface
    border.color: Theme.line

    Text {
        id: label

        anchors.centerIn: parent
        color: Theme.textStrong
        font { family: Theme.font; pixelSize: Theme.fontSize(18) }
    }
    Press {
        name: button.name
        onActivated: button.activated()
    }
    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
}
