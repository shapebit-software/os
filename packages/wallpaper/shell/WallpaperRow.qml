// The wallpaper in Settings > Desktop: what it is now, and its title, and
// Change…, which opens the Wallpapers page (WallpapersPage.qml): a wide
// control of a row (SettingsRow.qml).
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

    spacing: 16

    Item {
        width: Math.round(wallpaperRow.width * 0.4)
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
        anchors.verticalCenter: parent.verticalCenter
        width: wallpaperRow.width * 0.6 - wallpaperRow.spacing
        spacing: 10

        Text {
            width: parent.width
            text: WallpaperSettings.titleOf(wallpaperRow.adaptive || WallpaperSettings.wallpaper)
            elide: Text.ElideRight
            color: Theme.textStrong
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
        DialogButton {
            text: qsTr("Change…")
            onActivated: wallpaperRow.row?.open()
        }
    }
}
