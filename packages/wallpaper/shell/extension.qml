// What the wallpaper adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/wallpaper.qml, with
// its QML as the module qs.wallpaper beside it: the wallpaper below every
// window, what it is in Settings > Desktop, the Wallpapers page to choose
// one and add one's own, and the backdrop it provides to what shows the
// empty desktop, such as Settings and the lock screen.
import QtQuick
import qs.controls
import qs.services
import qs.wallpaper

Extension {
    name: "wallpaper"
    api: 2
    surfaces: [wallpaper]
    rows: ({ desktop: [
        { label: "Wallpaper", detail: "A picture, or an adaptive wallpaper that changes with the season and the time of day",
          kind: "wide", control: row, open: () => Extensions.openPage("wallpapers") },
    ] })
    pages: ({
        "wallpapers": { title: "Wallpapers", section: "desktop", component: page },
    })
    provides: ({ backdrop: backdrop })

    property Component wallpaper: Component { Wallpaper {} }
    property Component row: Component { WallpaperRow {} }
    property Component page: Component { WallpapersPage {} }
    property Component backdrop: Component { Backdrop {} }
}
