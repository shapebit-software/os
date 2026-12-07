// The network's button on a bar, which the shell places by its name,
// "network" (extension.qml, Extensions.qml): it opens the network panel
// (NetworkPanel.qml).
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services

BarButton {
    id: button

    open: isOpen("network")
    onClicked: toggle("network")

    Icon {
        strokes: "M2.4 6.2a8 8 0 0 1 11.2 0M4.7 8.7a4.9 4.9 0 0 1 6.6 0"
        fills: "M7.1 11.6a0.9 0.9 0 1 0 1.8 0a0.9 0.9 0 1 0-1.8 0z"
        capStyle: ShapePath.SquareCap
    }
}
