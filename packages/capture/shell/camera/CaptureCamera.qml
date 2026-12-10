// The camera outside the overlay, on its screen: round in the corner over a
// screen recording, larger during a camera recording and its timer, with a
// red dot while it records. It is dragged where the person wants it, and
// stays there. Where it is, is the screen's: not mirrored.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.controls
import qs.services
import qs.capture

PanelWindow {
    id: cameraWindow

    // The screen it is for: `screen` follows this, and changes as it shows.
    required property ShellScreen display
    readonly property bool round: Capture.cameraWindow === "bubble"
    // Its bottom right corner, from the screen's.
    property point offset: Qt.point(Theme.gap * 3, Theme.gap * 3 + 72)

    screen: display
    visible: Capture.screen === display && Capture.cameraWindow !== ""
    color: "transparent"
    // Not the overlay's namespace: a screen recording has the bubble.
    WlrLayershell.namespace: "camera"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    // Only the camera takes the pointer.
    mask: Region { item: liveCamera }

    CaptureCameraView {
        id: liveCamera

        x: Math.max(0, Math.min(cameraWindow.width - width, cameraWindow.width - width - cameraWindow.offset.x))
        y: Math.max(0, Math.min(cameraWindow.height - height, cameraWindow.height - height - cameraWindow.offset.y))
        width: cameraWindow.round ? 200 : 384
        height: cameraWindow.round ? 200 : 216
        corner: cameraWindow.round ? width / 2 : 16
        shadow: true

        Rectangle {
            visible: Capture.recording && Capture.recordingKind === "Camera"
            x: cameraWindow.round ? (liveCamera.width - width) / 2 : 14
            y: 14
            width: 12
            height: 12
            radius: 6
            color: Theme.record
            border.color: Theme.textOnDark
            border.width: 1.5
        }
        DragHandler {
            target: null
            cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property point from
            onActiveChanged: from = cameraWindow.offset
            onTranslationChanged: cameraWindow.offset = Qt.point(
                Math.max(0, Math.min(cameraWindow.width - liveCamera.width, from.x - translation.x)),
                Math.max(0, Math.min(cameraWindow.height - liveCamera.height, from.y - translation.y)))
        }
    }

    NotMirrored {
        item: cameraWindow.contentItem
    }
}
