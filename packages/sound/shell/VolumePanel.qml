// The panel of a sound device, the output or the input: a mute button, the
// device's name and volume, and a slider; for the input, how loud it hears
// while the panel is open. Then the other devices to choose from, if there
// are; the applications that play, each with its volume, or those that
// record, each of which can be muted; and what the panel's user adds, such
// as what plays (NowPlaying.qml).
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell.Services.Pipewire
import qs.controls
import qs.services
import qs.sound

BarPanel {
    id: panel

    property PwNode node
    // The devices of its kind, the one in use among them, and what chooses
    // one (Audio.qml); and the applications that play, for the output.
    property var devices: []
    property var choose: null
    property var streams: []
    // The device's icon, as for Icon, and the line drawn over it when muted.
    property string strokes
    property string fills
    property string mutedStroke
    // Whether `strokes` still show when muted; the speaker loses its waves.
    property bool wavesWhenMuted: true
    // The input's panel: its level, and the applications that record.
    property bool hears

    // The level is measured only while a meter shows it (Audio.qml).
    readonly property bool measuring: hears && visible
    onMeasuringChanged: Audio.meter(measuring)
    Component.onDestruction: {
        if (measuring)
            Audio.meter(false);
    }

    readonly property bool muted: node?.audio?.muted ?? false
    readonly property real volume: node?.audio?.volume ?? 0

    Row {
        width: parent.width
        spacing: 12

        Rectangle {
            id: mute

            width: 36
            height: 36
            color: panel.muted ? Theme.dangerInk : Theme.veil(muteHover.hovered ? 0.12 : 0.08)

            Icon {
                anchors.centerIn: parent
                color: panel.muted ? Theme.textOnAccent : Theme.ink
                strokes: panel.muted && !panel.wavesWhenMuted ? "" : panel.strokes
                fills: panel.fills
            }
            Icon {
                anchors.centerIn: parent
                visible: panel.muted
                color: Theme.textOnAccent
                strokeWidth: 1.6
                strokes: panel.mutedStroke
            }

            Press {
                name: panel.muted ? qsTr("Unmute") : qsTr("Mute")
                onActivated: Audio.toggleMute(panel.node)
            }
            HoverHandler {
                id: muteHover
                cursorShape: Qt.PointingHandCursor
            }
        }

        Column {
            width: parent.width - mute.width - parent.spacing - 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 9

            Item {
                width: parent.width
                height: name.height

                Text {
                    id: name
                    width: parent.width - percent.width - 8
                    elide: Text.ElideRight
                    text: panel.node?.description || panel.node?.nickname || qsTr("No device")
                    color: Theme.inkSoft
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
                Text {
                    id: percent
                    anchors.right: parent.right
                    anchors.baseline: name.baseline
                    text: Math.round(panel.volume * 100) + "%"
                    color: Theme.inkFaint
                    font { family: Theme.mono; pixelSize: Theme.fontSize(10) }
                }
            }

            Slider {
                width: parent.width
                opacity: panel.muted ? 0.35 : 1
                value: panel.volume
                onMoved: value => {
                    if (panel.node?.audio)
                        panel.node.audio.volume = value;
                }
            }

            // How loud it hears: speak to see it move.
            Rectangle {
                visible: panel.hears
                width: parent.width
                height: 4
                radius: 2
                color: Theme.veil(0.1)

                Rectangle {
                    width: parent.width * Math.min(1, Audio.level)
                    height: parent.height
                    radius: 2
                    color: Theme.accent

                    Behavior on width {
                        NumberAnimation { duration: Theme.duration(90) }
                    }
                }
            }
        }
    }

    // The devices to choose from.
    Column {
        visible: panel.devices.length > 1
        width: parent.width
        spacing: 2

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.veil(0.1)
        }
        Repeater {
            model: panel.devices

            Rectangle {
                id: device

                required property PwNode modelData
                readonly property bool active: modelData === panel.node

                width: parent.width
                height: 32
                color: deviceHover.hovered ? Theme.veil(0.07) : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 40
                    elide: Text.ElideRight
                    text: Audio.nameOf(device.modelData)
                    color: Theme.ink
                    font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: device.active ? Font.DemiBold : Font.Normal }
                }
                Icon {
                    visible: device.active
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 13
                    strokeWidth: 1.8
                    capStyle: ShapePath.RoundCap
                    color: Theme.accentText
                    strokes: "M3.5 8.4l3 3 6-6.6"
                }
                Press {
                    name: device.modelData.description ?? device.modelData.name ?? ""
                    onActivated: panel.choose?.(device.modelData)
                }
                HoverHandler {
                    id: deviceHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }

    // The applications that play, each with its volume.
    Column {
        visible: panel.streams.length > 0
        width: parent.width
        spacing: 8

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.veil(0.1)
        }
        Repeater {
            model: panel.streams

            Column {
                id: stream

                required property PwNode modelData

                width: parent.width
                spacing: 5

                Text {
                    // As wide as the stream less its margins: not mirrored.
                    x: 2
                    width: parent.width - 4
                    elide: Text.ElideRight
                    text: Audio.streamName(stream.modelData)
                    color: Theme.inkSoft
                    font { family: Theme.font; pixelSize: Theme.fontSize(11) }
                }
                Slider {
                    width: parent.width
                    value: stream.modelData.audio?.volume ?? 0
                    onMoved: value => {
                        if (stream.modelData.audio)
                            stream.modelData.audio.volume = value;
                    }
                }
            }
        }
    }

    // The applications that record, each of which can be muted.
    Column {
        visible: panel.hears && Audio.recorders.length > 0
        width: parent.width
        spacing: 2

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.veil(0.1)
        }
        Repeater {
            model: panel.hears ? Audio.recorders : []

            Rectangle {
                id: recorder

                required property var modelData
                readonly property var stream: modelData.target
                readonly property bool muted: stream?.audio?.muted ?? false

                width: parent.width
                height: 32
                color: recorderHover.hovered ? Theme.veil(0.07) : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 40
                    elide: Text.ElideRight
                    text: Audio.streamName(recorder.stream)
                    color: recorder.muted ? Theme.inkFaint : Theme.ink
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }
                Icon {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    height: 14
                    color: recorder.muted ? Theme.dangerInk : Theme.inkSoft
                    strokes: panel.strokes + (recorder.muted ? panel.mutedStroke : "")
                }
                Press {
                    name: recorder.muted ? qsTr("Unmute %1").arg(Audio.streamName(recorder.stream))
                        : qsTr("Mute %1").arg(Audio.streamName(recorder.stream))
                    checkable: true
                    checked: recorder.muted
                    onActivated: Audio.toggleMute(recorder.stream)
                }
                HoverHandler {
                    id: recorderHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }
}
