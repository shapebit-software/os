// What makes the item it fills a button: a tap, Space or Enter once the
// keyboard is on it (Tab), and a screen reader's press, by its name; with
// `checkable`, a toggle or a choice, which says whether it is `checked`. It
// shows the focus ring. A right click, the Menu key, or Shift+F10 is
// rightClicked, with Qt.RightButton among acceptedButtons for the pointer. In place of a bare TapHandler, so that nothing
// answers only the pointer (packages/shell/tests/test_accessible.py).
import QtQuick
import qs.controls
import qs.services

Item {
    id: press

    // What it does or is, for a screen reader, such as "Close" or a file's
    // name, and more about it.
    property string name
    property string description
    property int role: Accessible.Button
    property bool checkable
    property bool checked
    // Past the item's edges, for the pointer to aim at.
    property real margin
    property alias acceptedButtons: tap.acceptedButtons
    signal activated
    signal rightClicked

    anchors.fill: parent
    activeFocusOnTab: enabled && visible

    Accessible.role: role
    Accessible.name: name
    Accessible.description: description
    Accessible.checkable: checkable
    Accessible.checked: checked
    Accessible.onPressAction: activated()
    Accessible.onToggleAction: activated()
    Keys.onSpacePressed: activated()
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()
    // The right click's: the Menu key, or Shift+F10.
    Keys.onMenuPressed: rightClicked()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier) {
            rightClicked();
            event.accepted = true;
        }
    }

    FocusRing {}
    TapHandler {
        id: tap

        margin: press.margin
        onTapped: (point, button) => button === Qt.RightButton ? press.rightClicked() : press.activated()
    }
}
