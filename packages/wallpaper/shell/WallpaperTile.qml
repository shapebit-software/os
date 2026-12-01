// One wallpaper, or one of an adaptive wallpaper's states, in Settings'
// Wallpapers (WallpapersPage.qml): its preview, its title below, a mark,
// such as Adaptive, and a ring while it is the one chosen. One's own can be
// deleted, after asking.
import QtQuick
import qs.controls
import qs.services
import Wallpaper as Backgrounds

Column {
    id: tile

    // Its preview, a file (WallpaperSettings.previewOf), and its title.
    property string preview
    property string title
    property string mark
    property bool current
    property bool deletable
    property bool asking
    signal chosen
    signal deleted

    spacing: 6

    Accessible.role: Accessible.Button
    Accessible.name: title + (mark ? ", " + mark : "")

    Item {
        width: tile.width
        height: Math.round(width * 9 / 16)

        Rectangle {
            visible: tile.current
            anchors.fill: parent
            anchors.margins: -4
            color: Theme.surface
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
            fade: 0
        }
        Rectangle {
            visible: tile.mark !== ""
            anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
            width: markText.implicitWidth + 12
            height: 18
            radius: Theme.rounded ? 9 : 0
            color: Theme.surface
            border.color: Theme.line

            Text {
                id: markText
                anchors.centerIn: parent
                text: tile.mark
                color: Theme.textBody
                font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
            }
        }

        TapHandler {
            onTapped: tile.asking ? tile.asking = false : tile.chosen()
        }
        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }

        // One's own: deleted after asking.
        Rectangle {
            visible: tile.deletable && hover.hovered && !tile.asking
            anchors { right: parent.right; top: parent.top; margins: 6 }
            width: 22
            height: 22
            radius: Theme.rounded ? 11 : 0
            color: Theme.surface
            border.color: Theme.line

            Icon {
                anchors.centerIn: parent
                height: 10
                gridWidth: 10
                gridHeight: 10
                strokeWidth: 1.4
                color: Theme.textBody
                strokes: "M2 2l6 6M8 2l-6 6"
            }
            TapHandler {
                onTapped: tile.asking = true
            }
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Delete %1").arg(tile.title)
        }
        Rectangle {
            visible: tile.asking
            anchors.fill: parent
            color: Theme.scrim(0.6)

            Column {
                anchors.centerIn: parent
                spacing: 8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Delete it?")
                    color: Theme.textOnDark
                    font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                }
                Row {
                    spacing: 6

                    DialogButton {
                        width: 70
                        text: qsTr("Delete")
                        strong: true
                        onActivated: {
                            tile.asking = false;
                            tile.deleted();
                        }
                    }
                    DialogButton {
                        width: 70
                        text: qsTr("Keep")
                        onActivated: tile.asking = false
                    }
                }
            }
        }
    }

    Text {
        width: tile.width
        text: tile.title
        elide: Text.ElideRight
        color: tile.current ? Theme.textStrong : Theme.textBody
        font { family: Theme.font; pixelSize: 12; weight: tile.current ? Font.Medium : Font.Normal }
    }
}
