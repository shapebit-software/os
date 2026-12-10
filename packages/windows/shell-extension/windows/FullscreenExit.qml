// The way out of full screen on one screen: while a window covers it, the
// pointer in the top right corner shows a button that ends full screen.
// The screen's corner, in every language: not mirrored.
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.controls
import qs.services

PanelWindow {
    id: corner

    required property ShellScreen modelData

    readonly property HyprlandWorkspace workspace: Hyprland.monitorFor(modelData)?.activeWorkspace ?? null
    readonly property bool shown: hover.hovered

    screen: modelData
    visible: workspace?.hasFullscreen ?? false
    // Above the full screen window, which covers the other layers.
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "fullscreen"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    implicitWidth: 76
    implicitHeight: 76
    color: "transparent"
    // A thin strip in the corner takes the pointer; once it is there, the
    // whole corner does.
    mask: Region {
        x: corner.shown ? 0 : corner.width - 10
        width: corner.shown ? corner.width : 10
        height: corner.shown ? corner.height : 10
    }

    HoverHandler {
        id: hover
    }

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        width: 30
        height: 30
        radius: 15
        color: buttonHover.hovered ? Theme.dangerFill : Theme.hud(0.72)
        border.color: Theme.sheen(0.18)
        opacity: corner.shown ? 1 : 0
        transform: Translate { y: corner.shown ? 0 : -6 }

        Behavior on opacity { NumberAnimation { duration: Theme.duration(140) } }

        Icon {
            anchors.centerIn: parent
            height: 12
            gridWidth: 12
            gridHeight: 12
            strokeWidth: 1.5
            capStyle: ShapePath.SquareCap
            color: Theme.textBright
            strokes: "M2 2l8 8M10 2l-8 8"
        }

        // Pointer only: Super+F ends full screen too.
        TapHandler {
            onTapped: Compositor.exitFullscreen(corner.workspace.id)
        }
        HoverHandler {
            id: buttonHover
            cursorShape: Qt.PointingHandCursor
        }
    }

    NotMirrored {
        item: corner.contentItem
    }
}
