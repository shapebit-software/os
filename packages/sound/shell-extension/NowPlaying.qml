// What plays, at the bottom of the sound's panel (VolumePanel.qml): the
// player that the media keys control (Audio.player), its picture, title and
// artist, and previous, play or pause, and next. Only while it has a track.
import QtQuick
import Quickshell.Services.Mpris
import qs.controls
import qs.services
import qs.sound

Column {
    id: playing

    readonly property MprisPlayer player: Audio.player

    visible: (player?.trackTitle ?? "") !== ""
    width: parent?.width ?? 0
    spacing: 8

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.veil(0.1)
    }

    Row {
        width: parent.width
        spacing: 10

        Rectangle {
            id: cover

            width: 40
            height: 40
            color: Theme.veil(0.08)
            clip: true

            Image {
                id: art
                anchors.fill: parent
                source: playing.player ? playing.player.trackArtUrl : ""
                sourceSize: Qt.size(80, 80)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Icon {
                visible: art.status !== Image.Ready
                anchors.centerIn: parent
                color: Theme.inkFaint
                strokes: "M6 12a2 2 0 1 1-4 0a2 2 0 1 1 4 0zM6 12V3.5l7-1.5v8.5M13 10.5a2 2 0 1 1-4 0a2 2 0 1 1 4 0"
            }
        }

        Column {
            width: parent.width - cover.width - controls.width - 2 * parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: playing.player?.trackTitle ?? ""
                color: Theme.ink
                font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: playing.player?.trackArtist || playing.player?.identity || ""
                color: Theme.inkFaint
                font { family: Theme.font; pixelSize: Theme.fontSize(11) }
            }
        }

        // Not mirrored: media controls read the same in every language.
        Row {
            id: controls

            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: [
                    { name: qsTr("Previous"), fills: "M3.5 3h1.6v10H3.5zM13 3.2v9.6L6 8z", can: playing.player?.canGoPrevious ?? false,
                      run: () => playing.player.previous() },
                    { name: playing.player?.isPlaying ? qsTr("Pause") : qsTr("Play"),
                      fills: playing.player?.isPlaying ? "M4.5 3.2h2.4v9.6H4.5zM9.1 3.2h2.4v9.6H9.1z" : "M5 3.2v9.6L12.8 8z",
                      can: playing.player?.canTogglePlaying ?? false, run: () => playing.player.togglePlaying() },
                    { name: qsTr("Next"), fills: "M10.9 3h1.6v10h-1.6zM3 3.2v9.6L10 8z", can: playing.player?.canGoNext ?? false,
                      run: () => playing.player.next() },
                ]

                Rectangle {
                    id: control

                    required property var modelData

                    width: 26
                    height: 26
                    opacity: modelData.can ? 1 : 0.35
                    color: controlHover.hovered && modelData.can ? Theme.veil(0.1) : "transparent"

                    Icon {
                        anchors.centerIn: parent
                        height: 13
                        color: Theme.ink
                        fills: control.modelData.fills
                    }
                    Press {
                        name: control.modelData.name
                        enabled: control.modelData.can
                        onActivated: control.modelData.run()
                    }
                    HoverHandler {
                        id: controlHover
                        cursorShape: control.modelData.can ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
            }
        }
    }
}
