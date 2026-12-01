// The sound on a bar, which opens its panel (VolumePanel.qml); a right click
// mutes it.
import QtQuick
import qs.controls
import qs.services
import qs.sound

BarButton {
    id: button

    readonly property bool muted: Audio.output?.audio?.muted ?? false

    open: isOpen("sound")
    onClicked: toggle("sound")
    onRightClicked: {
        if (Audio.output?.audio)
            Audio.output.audio.muted = !Audio.output.audio.muted;
    }

    Icon {
        strokes: button.muted ? "" : "M10.8 5.9a3 3 0 0 1 0 4.2M12.7 4.2a5.6 5.6 0 0 1 0 7.6"
        fills: "M3 6.2h2.2L8.6 3.4v9.2L5.2 9.8H3z"
    }
    Icon {
        visible: button.muted
        color: Theme.danger
        strokeWidth: 1.6
        strokes: "M10.6 6l4 4M14.6 6l-4 4"
    }
}
