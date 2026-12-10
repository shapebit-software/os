// In the middle of the capture overlay (CaptureWindow.qml), what a recording
// that picks nothing on the screen records: for the voice, a microphone; for
// the camera, what it sees, mirrored, round with the bubble as it will show
// while recording.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.controls
import qs.services
import "../icons.js" as Icons
import qs.capture

Item {
    id: preview

    required property CaptureWindow window
    readonly property bool shown: !window.marking && !window.picks

    Column {
        anchors.centerIn: parent
        visible: preview.shown && Capture.kind === "Voice"
        spacing: 14

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 96
            height: 96
            radius: 48
            color: Theme.scrim(0.5)

            Icon {
                anchors.centerIn: parent
                height: 44
                gridWidth: 20
                gridHeight: 20
                strokeWidth: 1.4
                capStyle: ShapePath.RoundCap
                color: Theme.textOnDark
                strokes: Icons.microphone
            }
        }
        Hint {
            text: CaptureSettings.skipSilence ? qsTr("Your voice, without its silences") : qsTr("Your voice")
        }
    }

    Column {
        anchors.centerIn: parent
        visible: preview.shown && Capture.kind === "Camera"
        spacing: 14

        CaptureCameraView {
            visible: Capture.hasCamera
            width: CaptureSettings.bubble ? height : Math.min(720, preview.window.width * 0.5)
            height: CaptureSettings.bubble ? Math.min(360, preview.window.height * 0.4) : width * 9 / 16
            corner: CaptureSettings.bubble ? width / 2 : 18
        }
        Hint {
            visible: !Capture.hasCamera
            text: qsTr("No camera found")
        }
    }

    // A line of text on the dimmed screen.
    component Hint: Text {
        anchors.horizontalCenter: parent?.horizontalCenter
        color: Theme.textOnDark
        style: Text.Raised
        styleColor: Theme.shadow(0.4)
        font { family: Theme.font; pixelSize: Theme.fontSize(15); weight: Font.Medium }
    }
}
