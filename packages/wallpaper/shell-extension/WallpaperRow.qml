// The wallpaper in Settings > Appearance: what it is now, with its title over
// it, which a click opens the Wallpapers page from (WallpapersPage.qml): a
// wide control of a row (SettingsRow.qml).
import QtQuick
import qs.controls
import qs.services
import qs.wallpaper
import ShapeBit.Wallpaper as Backgrounds

Item {
    id: wallpaperRow

    // The row (SettingsRow.qml), with open(), for the page.
    property var row
    readonly property string adaptive: WallpaperSettings.adaptiveOf(WallpaperSettings.wallpaper)

    implicitHeight: preview.height

    Item {
        id: preview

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
        // Its title, on a chip that reads over any picture.
        Rectangle {
            anchors { left: parent.left; top: parent.top; margins: 8 }
            width: Math.min(title.implicitWidth + 16, parent.width - 16)
            height: 22
            radius: 11
            color: Theme.surface
            opacity: 0.9

            Text {
                id: title

                anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                verticalAlignment: Text.AlignVCenter
                text: WallpaperSettings.titleOf(wallpaperRow.adaptive || WallpaperSettings.wallpaper)
                elide: Text.ElideRight
                color: Theme.textStrong
                font { family: Theme.font; pixelSize: Theme.fontSize(12); weight: Font.Medium }
            }
        }
        Press {
            name: qsTr("Wallpaper: %1").arg(WallpaperSettings.titleOf(wallpaperRow.adaptive || WallpaperSettings.wallpaper))
            onActivated: wallpaperRow.row?.open()
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }
}
