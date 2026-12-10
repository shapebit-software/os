// After a screenshot saved without markup: a flash on its screen where it was
// taken. Where, is the screen's: not mirrored.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.controls
import qs.services
import qs.capture

PanelWindow {
    id: confirmation

    // The screen it is for: `screen` follows this, and changes as it shows.
    required property ShellScreen display
    property rect area

    screen: display
    visible: flash.running
    color: "transparent"
    WlrLayershell.namespace: "capture"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region {}

    Connections {
        target: Capture

        function onShot() {
            if (Capture.screen !== confirmation.display)
                return;
            confirmation.area = Capture.area;
            flash.restart();
        }
    }

    Rectangle {
        x: confirmation.area.x
        y: confirmation.area.y
        width: confirmation.area.width
        height: confirmation.area.height
        color: Theme.surface
        opacity: 0

        NumberAnimation on opacity {
            id: flash
            running: false
            from: 0.8
            to: 0
            duration: Theme.duration(450)
            easing.type: Easing.OutCubic
        }
    }

    NotMirrored {
        item: confirmation.contentItem
    }
}
