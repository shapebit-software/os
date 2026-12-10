// The time a dwell click has left, as a ring filling around the pointer on
// the screen it rests on (Accessibility.dwell); it takes no input.
// Around the pointer, on the screen: not mirrored.
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.accessibility
import qs.controls

PanelWindow {
    id: ring

    required property ShellScreen modelData
    readonly property point at: Qt.point(Accessibility.dwellAt.x - modelData.x, Accessibility.dwellAt.y - modelData.y)
    readonly property bool here: Accessibility.dwell > 0 && at.x >= 0 && at.y >= 0 && at.x < modelData.width && at.y < modelData.height

    screen: modelData
    visible: here
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "dwell"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}

    Shape {
        x: ring.at.x - 20
        y: ring.at.y - 20
        width: 40
        height: 40
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: Theme.accent
            strokeWidth: 4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: 20
                centerY: 20
                radiusX: 16
                radiusY: 16
                startAngle: -90
                sweepAngle: 360 * Accessibility.dwell
            }
        }
    }

    NotMirrored {
        item: ring.contentItem
    }
}
