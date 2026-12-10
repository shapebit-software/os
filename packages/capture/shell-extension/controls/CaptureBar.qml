// A panel at the bottom center of the capture overlay, in one row: the
// capture panel (CapturePanel.qml) or the markup bar (CaptureMarkupBar.qml).
// Rounded always, as the design has it, whatever the windows' corners. Where
// it is, is the screen's: not mirrored.
import QtQuick
import QtQuick.Effects
import qs.services

Item {
    id: bar

    default property alias items: barRow.data
    readonly property real padding: 6
    // An item in the bar that stays in the middle of the screen, or none
    // for the whole bar; the bar stays on the screen.
    property Item pivot

    x: Math.max(Theme.gap, Math.min(parent.width - width - Theme.gap, pivot
        ? parent.width / 2 - padding - pivot.x - pivot.width / 2
        : (parent.width - width) / 2))
    y: parent.height - height - (Shell.barAt("Bottom") && Shell.floats(Shell.barAt("Bottom")) ? Theme.gap : 28)
    width: barRow.width + 2 * padding
    height: barRow.height + 2 * padding

    RectangularShadow {
        anchors.fill: parent
        offset.y: 8
        blur: 24
        radius: 18
        color: Theme.shadow(0.3)
    }
    Rectangle {
        anchors.fill: parent
        radius: 18
        color: Theme.paneFill
    }
    Row {
        id: barRow

        x: bar.padding
        y: bar.padding
        spacing: 4
    }
}
