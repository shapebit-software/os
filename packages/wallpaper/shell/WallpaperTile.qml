// One wallpaper, or one of an adaptive wallpaper's states, in Settings'
// Wallpapers (WallpapersPage.qml): its preview and, below, its title; a
// ring while it is the one chosen, and a small mark on an adaptive one.
// One's own shows ×, on the pointer, which then asks Delete.
import QtQuick
import qs.controls
import qs.services
import ShapeBit.Wallpaper as Backgrounds

Column {
    id: tile

    // Its preview, a file (WallpaperSettings.previewOf), and its title.
    property string preview
    property string title
    property bool adaptive
    property bool current
    property bool deletable
    property bool asking
    signal chosen
    signal deleted

    spacing: 6

    Item {
        width: tile.width
        height: Math.round(width * 9 / 16)

        Rectangle {
            visible: tile.current
            anchors.fill: parent
            anchors.margins: -3
            color: "transparent"
            border.width: 2
            border.color: Theme.accent
        }
        Rectangle {
            anchors.fill: parent
            color: Theme.fill
        }
        Backgrounds.Backdrop {
            anchors.fill: parent
            file: tile.preview
            transition: ({ style: "crossfade", seconds: 0, video: "" })
        }
        // An adaptive wallpaper: two arrows round.
        Rectangle {
            visible: tile.adaptive
            anchors { left: parent.left; top: parent.top; margins: 6 }
            width: 18
            height: 18
            radius: 9
            color: Theme.surface
            opacity: 0.9

            Icon {
                anchors.centerIn: parent
                height: 10
                gridWidth: 12
                gridHeight: 12
                strokeWidth: 1.3
                color: Theme.textBody
                strokes: "M2.5 6a3.5 3.5 0 0 1 6-2.5M9.5 6a3.5 3.5 0 0 1-6 2.5M8.6 1.6v2h-2M3.4 10.4v-2h2"
            }
        }

        Press {
            name: tile.title
            onActivated: tile.chosen()
        }
        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: if (!hovered)
                tile.asking = false
        }

        // One's own: ×, then Delete.
        Rectangle {
            visible: tile.deletable && (hover.hovered || tile.asking)
            anchors { right: parent.right; top: parent.top; margins: 6 }
            width: tile.asking ? deleteText.implicitWidth + 16 : 20
            height: 20
            radius: 10
            color: tile.asking ? Theme.dangerFill : Theme.surface
            opacity: 0.95

            Icon {
                anchors.centerIn: parent
                visible: !tile.asking
                height: 8
                gridWidth: 10
                gridHeight: 10
                strokeWidth: 1.5
                color: Theme.textBody
                strokes: "M2 2l6 6M8 2l-6 6"
            }
            Text {
                id: deleteText
                anchors.centerIn: parent
                visible: tile.asking
                text: qsTr("Delete")
                color: Theme.textOnAccent
                font { family: Theme.font; pixelSize: Theme.fontSize(11); weight: Font.Medium }
            }
            Press {
                name: tile.asking ? qsTr("Delete %1, sure?").arg(tile.title) : qsTr("Delete %1").arg(tile.title)
                onActivated: {
                    if (tile.asking) {
                        tile.asking = false;
                        tile.deleted();
                    } else {
                        tile.asking = true;
                    }
                }
            }
        }
    }

    Text {
        width: tile.width
        text: tile.title
        elide: Text.ElideRight
        color: tile.current ? Theme.textStrong : Theme.textMuted
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
    }
}
