// The network's button on a bar, which the shell places by its name,
// "network" (feature.qml, Features.qml): it opens the network panel
// (NetworkPanel.qml).
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services

BarButton {
    id: button

    // The ShellBar, its half size, and its size, which the shell gives a
    // feature's item once made (ShellItem.qml).
    property var bar: null
    property bool half

    tile: bar?.dock ?? false
    open: Shell.isOpen("network", bar?.modelData?.name ?? "")
    onClicked: bar?.open("network", button)

    Icon {
        strokes: "M2.4 6.2a8 8 0 0 1 11.2 0M4.7 8.7a4.9 4.9 0 0 1 6.6 0"
        fills: "M7.1 11.6a0.9 0.9 0 1 0 1.8 0a0.9 0.9 0 1 0-1.8 0z"
        capStyle: ShapePath.SquareCap
    }
}
