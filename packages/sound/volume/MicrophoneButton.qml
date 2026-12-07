// The microphone on a bar, which opens its panel (VolumePanel.qml); a right
// or a middle click mutes it, and the wheel changes its volume. While an
// application records, the microphone fills from below as loud as it hears
// (Audio.qml): its capsule, cut at the level.
import QtQuick
import qs.controls
import qs.services
import qs.sound

BarButton {
    id: button

    readonly property string icon: "M5.6 4.2a2.4 2.4 0 0 1 4.8 0v3.2a2.4 2.4 0 0 1-4.8 0z"
        + "M3.4 7.6a4.6 4.6 0 0 0 9.2 0M8 12.2v2"

    open: isOpen("microphone")
    onClicked: toggle("microphone")
    onRightClicked: Audio.toggleMute(Audio.input)
    onMiddleClicked: Audio.toggleMute(Audio.input)
    onScrolled: steps => Audio.step(Audio.input, steps * 0.05)

    Icon { strokes: button.icon }
    Item {
        id: meter

        // The capsule's top and bottom on the 16-unit grid, drawn at 18.
        readonly property real unit: 18 / 16
        readonly property real upper: 1.8 * unit
        readonly property real lower: 9.8 * unit

        visible: Audio.recording
        width: 18
        height: 18

        Item {
            y: meter.lower - height
            width: parent.width
            height: (meter.lower - meter.upper) * Math.min(1, Audio.level)
            clip: true

            Behavior on height { NumberAnimation { duration: Theme.duration(90) } }

            Icon {
                y: -parent.y
                fills: "M5.6 4.2a2.4 2.4 0 0 1 4.8 0v3.2a2.4 2.4 0 0 1-4.8 0z"
            }
        }
    }
    Icon {
        visible: Audio.input?.audio?.muted ?? false
        color: Theme.danger
        strokeWidth: 1.6
        strokes: "M2.5 2.5l11 11"
    }
}
