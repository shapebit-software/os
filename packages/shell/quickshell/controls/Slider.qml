// A slider, as in the demo's panels: the track, the value in the accent, and a
// knob. Dragging or clicking reports the new value, from 0 to 1; so do the
// arrow keys, a step at a time, and Home and End. A screen reader reads its
// value from minimumValue, maximumValue, and stepSize, by Qt's names.
import QtQuick
import qs.controls
import qs.services

Item {
    id: slider

    property real value
    // What it sets, for a screen reader, such as its row's label.
    property string name
    readonly property real minimumValue: 0
    readonly property real maximumValue: 1
    readonly property real stepSize: 0.05
    signal moved(real value)

    height: 4
    activeFocusOnTab: true

    function report(x: real) {
        const along = LayoutMirroring.enabled ? width - x : x;
        moved(Math.max(0, Math.min(1, along / width)));
    }

    function step(by: real) {
        moved(Math.max(0, Math.min(1, Math.round((value + by) / stepSize) * stepSize)));
    }

    Accessible.role: Accessible.Slider
    Accessible.name: name
    Accessible.onIncreaseAction: step(stepSize)
    Accessible.onDecreaseAction: step(-stepSize)
    // Toward the end, which is the left where the windows mirror.
    Keys.onRightPressed: step(LayoutMirroring.enabled ? -stepSize : stepSize)
    Keys.onUpPressed: step(stepSize)
    Keys.onLeftPressed: step(LayoutMirroring.enabled ? stepSize : -stepSize)
    Keys.onDownPressed: step(-stepSize)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
            moved(event.key === Qt.Key_Home ? 0 : 1);
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 2
        color: Theme.veil(0.07)
    }
    // Filled from the start: the right, where the windows mirror.
    Rectangle {
        id: fill

        x: Mirror.x(fill, 0)
        width: parent.width * Math.min(1, slider.value)
        height: parent.height
        radius: 2
        color: Theme.accent
    }
    Rectangle {
        id: knob

        x: Mirror.x(knob, parent.width * Math.min(1, slider.value) - width / 2)
        y: -6
        width: 16
        height: 16
        radius: 8
        color: Theme.textOnAccent
        border.color: slider.activeFocus ? Theme.accent : Theme.veil(0.12)
        border.width: slider.activeFocus ? 2 : 1
    }
    MouseArea {
        anchors.fill: parent
        anchors.topMargin: -10
        anchors.bottomMargin: -10
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => slider.report(mouse.x)
        onPositionChanged: mouse => slider.report(mouse.x)
    }
}
