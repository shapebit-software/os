// In a capture bar (CaptureBar.qml), an option of the kind chosen, or Delete,
// Undo, and Redo: an icon, tinted while on, with its value in a badge when
// there is one. `tip` says what it is. The badge sits on the icon's corner,
// as the panel does not mirror: not mirrored.
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services

Rectangle {
    id: option

    property string badge
    property string strokes
    // An icon that points a way, mirrored right to left (Icon).
    property bool directional
    property string tip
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

    anchors.verticalCenter: parent?.verticalCenter
    width: 44
    height: 44
    radius: 12
    color: on ? Theme.accentSoft : Theme.veil(optionHover.hovered && enabled ? 0.06 : 0)

    FocusRing {
        radius: option.radius + outset
    }
    Icon {
        anchors.centerIn: parent
        height: 20
        gridWidth: 20
        gridHeight: 20
        strokeWidth: 1.6
        capStyle: ShapePath.RoundCap
        color: option.on ? Theme.accentText : Theme.inkSoft
        strokes: option.strokes
        directional: option.directional
    }
    Rectangle {
        visible: option.badge !== ""
        x: parent.width - width + 6
        y: -6
        width: Math.max(height, count.width + 8)
        height: 18
        radius: 9
        color: Theme.accent
        border.color: Theme.paneFill
        border.width: 1.5

        Text {
            id: count
            anchors.centerIn: parent
            text: option.badge
            color: Theme.textOnAccent
            font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Bold }
        }
    }

    TapHandler {
        enabled: option.enabled
        onTapped: option.activated()
    }
    HoverHandler {
        id: optionHover
        cursorShape: option.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
    Tooltip {
        target: option
        edge: "Bottom"
        text: option.tip
        hovered: optionHover.hovered
    }
}
