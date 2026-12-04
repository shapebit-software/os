// A switch, as in the demo: the accent with the knob right when on. Space or
// Enter turns it, and a screen reader hears it as a check box by its name.
import QtQuick
import qs.controls
import qs.services

Rectangle {
    id: control

    property bool on
    property color offColor: Theme.veil(0.12)
    // What it turns on, for a screen reader, such as its row's label.
    property string name
    signal toggled

    width: 30
    height: 17
    radius: 9
    color: on ? Theme.accent : offColor
    activeFocusOnTab: true

    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.checkable: true
    Accessible.checked: on
    Accessible.onToggleAction: control.toggled()
    Accessible.onPressAction: control.toggled()
    Keys.onSpacePressed: toggled()
    Keys.onReturnPressed: toggled()
    Keys.onEnterPressed: toggled()

    Rectangle {
        id: knob

        // On at the end: the left, where the windows mirror.
        x: Mirror.x(knob, control.on ? 15 : 2)
        y: 2
        width: 13
        height: 13
        radius: 7
        color: Theme.textOnAccent

        Behavior on x { NumberAnimation { duration: Theme.duration(120) } }
    }
    FocusRing {
        radius: control.radius + outset
    }
    // At least 24 px each way to aim at, past its edges.
    TapHandler {
        margin: 4
        onTapped: control.toggled()
    }
    HoverHandler {
        margin: 4
        cursorShape: Qt.PointingHandCursor
    }
}
