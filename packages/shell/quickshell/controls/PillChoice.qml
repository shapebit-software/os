// A small button in a pill (ButtonPill.qml): "strong", filled with the accent,
// for the one the person most likely wants. The pill takes no keyboard, so
// a screen reader reaches it only by its accessible tree.
import QtQuick
import qs.controls
import qs.services

Rectangle {
    id: choice

    property alias text: label.text
    property bool strong
    signal activated

    width: label.width + 16
    height: 22
    color: strong ? Theme.accent : choiceHover.hovered ? Theme.veil(0.12) : Theme.veil(0.07)
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: activated()
    Keys.onSpacePressed: activated()
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()

    Text {
        id: label
        anchors.centerIn: parent
        color: choice.strong ? Theme.textOnAccent : Theme.ink
        font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Medium }
    }
    FocusRing {}
    TapHandler {
        margin: 2
        onTapped: choice.activated()
    }
    HoverHandler {
        id: choiceHover
        cursorShape: Qt.PointingHandCursor
    }
}
