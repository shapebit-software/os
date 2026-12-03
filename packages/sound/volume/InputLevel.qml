// How loud the input hears, in Settings > Sound (Audio.qml): measured only
// while Settings is open and shows it.
import QtQuick
import qs.services
import qs.sound

Item {
    id: meter

    // The row it stands in (SettingsRow.qml).
    property var row
    readonly property bool measuring: Settings.openOn !== ""

    width: 180
    height: 8

    onMeasuringChanged: Audio.meter(measuring)
    Component.onCompleted: {
        if (measuring)
            Audio.meter(true);
    }
    Component.onDestruction: {
        if (measuring)
            Audio.meter(false);
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.fill
    }
    Rectangle {
        width: Math.max(height, parent.width * Audio.level)
        height: parent.height
        radius: height / 2
        visible: Audio.level > 0
        color: Theme.accent

        Behavior on width {
            NumberAnimation { duration: Theme.duration(90) }
        }
    }
}
