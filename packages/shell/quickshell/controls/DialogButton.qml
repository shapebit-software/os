// A button of the portals' dialogs (FileChooserDialog.qml,
// QuestionDialog.qml), as the account panel's: filled with the accent for
// the action itself. Space or Enter presses it.
import QtQuick
import qs.controls
import qs.services

Rectangle {
    id: button

    property alias text: label.text
    property bool strong
    signal activated

    width: Math.max(96, label.width + 32)
    height: 34
    color: strong ? Theme.accent : Theme.veil(buttonHover.hovered ? 0.1 : 0.05)
    activeFocusOnTab: enabled

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (enabled) activated()
    Keys.onSpacePressed: activated()
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()

    Text {
        id: label
        anchors.centerIn: parent
        color: button.strong ? Theme.textOnAccent : Theme.ink
        font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
    }
    FocusRing {}

    TapHandler {
        enabled: button.enabled
        onTapped: button.activated()
    }
    HoverHandler {
        id: buttonHover
        cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
