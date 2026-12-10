// In a capture bar (CaptureBar.qml), what to pick, or a markup tool: an
// icon, named by its tooltip; the chosen one raised in white.
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services

Rectangle {
    id: choice

    property string tip
    property string strokes
    property bool on
    signal activated

    activeFocusOnTab: enabled
    Accessible.role: Accessible.Button
    Keys.onSpacePressed: activated()
    Keys.onReturnPressed: activated()
    Accessible.onPressAction: activated()
    Accessible.name: tip
    Accessible.checkable: true
    Accessible.checked: on

    width: 52
    height: 52
    radius: 12
    color: on ? Theme.surface : Theme.veil(choiceHover.hovered ? 0.05 : 0)

    FocusRing {
        radius: choice.radius + outset
    }
    Rectangle {
        visible: choice.on
        anchors.fill: parent
        anchors.topMargin: 1
        z: -1
        radius: parent.radius
        color: Theme.veil(0.12)
    }
    Icon {
        anchors.centerIn: parent
        height: 20
        gridWidth: 20
        gridHeight: 20
        strokeWidth: 1.5
        capStyle: ShapePath.RoundCap
        color: choice.on ? Theme.accentText : Theme.inkSoft
        strokes: choice.strokes
    }

    TapHandler {
        onTapped: choice.activated()
    }
    HoverHandler {
        id: choiceHover
        cursorShape: Qt.PointingHandCursor
    }
    Tooltip {
        target: choice
        edge: "Bottom"
        text: choice.tip
        hovered: choiceHover.hovered
    }
}
