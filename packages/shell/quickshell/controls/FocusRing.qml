// The ring around a control that has the keyboard, in the accent, a little
// outside it, as every control the keyboard reaches shows (README's
// Accessibility). Put it in the control; it follows the control's
// activeFocus, which only the keyboard gives: taps do not take the focus.
// A round control sets its radius.
import QtQuick
import qs.services

Rectangle {
    // How far outside the control the ring stands.
    property real outset: 2

    anchors.fill: parent
    anchors.margins: -outset
    visible: (parent?.activeFocus ?? false) && Window.active
    color: "transparent"
    border.width: 2
    border.color: Theme.accent
}
