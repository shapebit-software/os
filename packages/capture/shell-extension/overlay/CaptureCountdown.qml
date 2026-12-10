// The capture timer's countdown, at the bottom of its screen, which lets
// clicks through to the screen.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.controls
import qs.services
import qs.capture

PanelWindow {
    id: countdownWindow

    // The screen it is for: `screen` follows this, and changes as it shows.
    required property ShellScreen display

    screen: display
    visible: Capture.screen === display && Capture.stage === "wait" && Capture.countdown > 0
    color: "transparent"
    WlrLayershell.namespace: "capture"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors.bottom: true
    implicitWidth: 72
    // The countdown, and the space below it.
    implicitHeight: 112
    mask: Region {}

    Rectangle {
        width: 72
        height: 72
        radius: 36
        color: Theme.scrim(0.7)

        Text {
            anchors.centerIn: parent
            text: Capture.countdown
            color: Theme.textOnDark
            font { family: Theme.font; pixelSize: Theme.fontSize(30); weight: Font.DemiBold }
        }
    }

    NotMirrored {
        item: countdownWindow.contentItem
    }
}
