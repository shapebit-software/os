// The wallpaper in Settings > Desktop: what it is now, large, its title and
// who made it, and Change…, which opens the Wallpapers page
// (WallpapersPage.qml): a wide control of a row (SettingsRow.qml).
import QtQuick
import qs.controls
import qs.services
import qs.wallpaper
import Wallpaper as Backgrounds

Row {
    id: wallpaperRow

    // The row (SettingsRow.qml), with open(), for the page.
    property var row
    readonly property string adaptive: WallpaperSettings.adaptiveOf(WallpaperSettings.wallpaper)
    readonly property bool changing: adaptive !== "" && adaptive === WallpaperSettings.wallpaper

    spacing: 16

    Item {
        width: Math.round(wallpaperRow.width * 0.45)
        height: Math.round(width * 9 / 16)

        Rectangle {
            anchors.fill: parent
            color: Theme.fill
        }
        Backgrounds.Backdrop {
            anchors.fill: parent
            file: WallpaperSettings.previewOf(WallpaperSettings.current)
            focusPoint: WallpaperSettings.focusPoint
        }
        TapHandler {
            onTapped: wallpaperRow.row?.open()
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    Column {
        width: wallpaperRow.width * 0.55 - wallpaperRow.spacing
        spacing: 6

        Text {
            width: parent.width
            text: wallpaperRow.adaptive && !wallpaperRow.changing
                ? WallpaperSettings.titleOf(wallpaperRow.adaptive) + " · " + WallpaperSettings.titleOf(WallpaperSettings.wallpaper)
                : WallpaperSettings.titleOf(WallpaperSettings.wallpaper)
            elide: Text.ElideRight
            color: Theme.textStrong
            font { family: Theme.font; pixelSize: 14; weight: Font.DemiBold }
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: wallpaperRow.changing ? qsTr("Adaptive: changes with the season and the time of day here")
                : wallpaperRow.adaptive ? qsTr("One picture of an adaptive wallpaper, kept") : ""
            wrapMode: Text.Wrap
            color: Theme.textMuted
            font { family: Theme.font; pixelSize: 12 }
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: WallpaperSettings.creditOf(wallpaperRow.adaptive || WallpaperSettings.wallpaper)
            wrapMode: Text.Wrap
            color: Theme.textFaint
            font { family: Theme.font; pixelSize: 11 }
        }
        Item {
            width: 1
            height: 6
        }
        DialogButton {
            text: qsTr("Change…")
            onActivated: wallpaperRow.row?.open()
        }
    }
}
