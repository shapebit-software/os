// The wallpapers to choose from in Settings > Desktop, and a picture of the
// person's own, which opens its page (extension.qml): a wide control of a
// row (SettingsRow.qml). An adaptive wallpaper's tile shows its picture now,
// marked; once it is chosen, its pictures follow, to keep one of them
// instead.
pragma ComponentBehavior: Bound
import QtQuick
import qs.controls
import qs.services
import qs.wallpaper
import Wallpaper as Backgrounds

Column {
    id: wallpapers

    // The row (SettingsRow.qml), with open(), for a picture of one's own.
    property var row
    readonly property real tileWidth: (width - 2 * 10) / 3
    // The adaptive wallpaper chosen, or whose picture is, or "".
    readonly property string adaptive: {
        const chosen = WallpaperSettings.wallpaper;
        const folder = chosen.includes("/") ? chosen.split("/")[0] : chosen;
        return WallpaperSettings.adaptive[folder] ? folder : "";
    }

    spacing: 14

    // One wallpaper to choose: `name`, as WallpaperSettings has it, drawn as
    // `shows`.
    component Tile: Item {
        id: tile

        required property string name
        property string shows: name
        property string mark
        readonly property bool current: WallpaperSettings.wallpaper === name

        Accessible.role: Accessible.Button
        Accessible.name: Backgrounds.Presets.title(name) + (mark ? ", " + mark : "")
        width: wallpapers.tileWidth
        height: Math.round(width * 0.62)

        Rectangle {
            visible: tile.current
            anchors.fill: parent
            anchors.margins: -4
            color: Theme.surface
            border.width: 2
            border.color: Theme.accent
        }
        Backgrounds.Backdrop {
            anchors.fill: parent
            name: tile.shows
            picture: WallpaperSettings.picture
        }
        Rectangle {
            visible: tile.mark !== ""
            anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
            width: label.implicitWidth + 12
            height: 18
            radius: Theme.rounded ? 9 : 0
            color: Theme.surface
            border.color: Theme.line

            Text {
                id: label
                anchors.centerIn: parent
                text: tile.mark
                color: Theme.textBody
                font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
            }
        }
        TapHandler {
            onTapped: WallpaperSettings.wallpaper = tile.name
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    Grid {
        columns: 3
        spacing: 10

        Repeater {
            model: WallpaperSettings.presets

            Tile {
                required property string modelData
                name: modelData
                shows: WallpaperSettings.adaptive[modelData] ? WallpaperSettings.resolve(modelData) : modelData
                mark: WallpaperSettings.adaptive[modelData] ? qsTr("Adaptive") : ""
            }
        }

        // A picture of one's own, or the way to choose one.
        Item {
            id: own

            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Your own picture")
            width: wallpapers.tileWidth
            height: Math.round(width * 0.62)

            Rectangle {
                visible: WallpaperSettings.wallpaper === "Image"
                anchors.fill: parent
                anchors.margins: -4
                color: Theme.surface
                border.width: 2
                border.color: Theme.accent
            }
            Rectangle {
                anchors.fill: parent
                color: Theme.surface
                border.color: Theme.lineStrong
                visible: !WallpaperSettings.image
            }
            Backgrounds.Backdrop {
                anchors.fill: parent
                visible: WallpaperSettings.image !== ""
                name: "Image"
                picture: WallpaperSettings.picture
            }
            Icon {
                anchors.centerIn: parent
                visible: !WallpaperSettings.image
                height: 12
                gridWidth: 12
                gridHeight: 12
                strokeWidth: 1.4
                color: Theme.textMuted
                strokes: "M6 1.5v9M1.5 6h9"
            }
            TapHandler {
                onTapped: wallpapers.row?.open()
            }
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }
        }
    }

    // The chosen adaptive wallpaper's pictures: it changing, or one kept.
    Text {
        visible: wallpapers.adaptive !== ""
        width: parent.width
        text: qsTr("%1 changes with the season and the time of day here. Or keep one of its pictures:")
            .arg(Backgrounds.Presets.title(wallpapers.adaptive))
        wrapMode: Text.Wrap
        color: Theme.textMuted
        font { family: Theme.font; pixelSize: 12 }
    }
    Grid {
        visible: wallpapers.adaptive !== ""
        columns: 3
        spacing: 10

        Tile {
            name: wallpapers.adaptive
            shows: WallpaperSettings.resolve(wallpapers.adaptive)
            mark: qsTr("Adaptive")
        }
        Repeater {
            model: WallpaperSettings.adaptive[wallpapers.adaptive] ?? []

            Tile {
                required property string modelData
                name: wallpapers.adaptive + "/" + modelData
                mark: Backgrounds.Presets.title(modelData)
            }
        }
    }
}
