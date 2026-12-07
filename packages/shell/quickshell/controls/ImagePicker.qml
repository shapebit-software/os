// A page of Settings for choosing a picture: the images in Pictures and its
// folders, newest first. A click on one picks it.
pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs.controls
import qs.services

Column {
    id: picker

    // The folder shown, inside Pictures.
    property url folder: "file://" + home + "/Pictures"
    readonly property string home: Quickshell.env("HOME")
    signal picked(string path)

    spacing: 12

    // The way back up, when inside a folder of Pictures.
    Text {
        visible: images.folder.toString() !== "file://" + picker.home + "/Pictures"
        text: "‹ " + images.parentFolder.toString().split("/").pop()
        color: Theme.accentText
        font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }

        Press {
            name: qsTr("Back to %1").arg(images.parentFolder.toString().split("/").pop())
            onActivated: images.folder = images.parentFolder
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    Grid {
        id: grid

        readonly property real tileWidth: (width - 3 * spacing) / 4

        width: parent.width
        columns: 4
        spacing: 10

        Repeater {
            model: FolderListModel {
                id: images

                folder: picker.folder
                nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.svg"]
                showDirsFirst: true
                showDotAndDotDot: false
                sortField: FolderListModel.Time
            }

            Item {
                id: tile

                required property string filePath
                required property string fileName
                required property bool fileIsDir

                width: grid.tileWidth
                height: Math.round(width * 0.62)
                clip: true

                Rectangle {
                    anchors.fill: parent
                    color: tileHover.hovered ? Theme.hoverStrong : Theme.fill
                    border.color: Theme.line
                }
                Image {
                    anchors.fill: parent
                    visible: !tile.fileIsDir
                    source: tile.fileIsDir ? "" : "file://" + tile.filePath
                    sourceSize.width: 320
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                // A folder: its name.
                Text {
                    anchors.centerIn: parent
                    width: parent.width - 16
                    visible: tile.fileIsDir
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    text: tile.fileName + " ›"
                    color: Theme.textBody
                    font { family: Theme.font; pixelSize: Theme.fontSize(12) }
                }

                Press {
                    name: tile.fileIsDir ? `Folder ${tile.fileName}` : tile.fileName
                    onActivated: tile.fileIsDir ? images.folder = "file://" + tile.filePath : picker.picked(tile.filePath)
                }
                HoverHandler {
                    id: tileHover
                    cursorShape: Qt.PointingHandCursor
                }
            }
        }
    }

    Text {
        visible: images.status === FolderListModel.Ready && images.count === 0
        text: qsTr("No pictures in this folder")
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: Theme.fontSize(13) }
    }
}
