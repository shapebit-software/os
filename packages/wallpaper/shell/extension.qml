// What the wallpaper adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/wallpaper.qml, with
// its QML as the module qs.wallpaper beside it: the wallpaper below every
// window, its choice in Settings > Desktop with a page for a picture of the
// person's own, and the backdrop it provides to what shows the empty
// desktop, such as Settings and the lock screen.
import QtQuick
import qs.controls
import qs.services
import qs.wallpaper

Extension {
    name: "wallpaper"
    api: 2
    surfaces: [wallpaper]
    rows: ({ desktop: [
        { label: "Wallpaper", detail: "Choose a preset or your own image", kind: "wide", control: choice,
          open: () => Extensions.openPage("wallpaper") },
    ] })
    pages: ({
        "wallpaper": { title: "Choose a wallpaper", section: "desktop", component: picker },
    })
    provides: ({ backdrop: backdrop })

    property Component wallpaper: Component { Wallpaper {} }
    property Component choice: Component { WallpaperChoice {} }
    property Component backdrop: Component { Backdrop {} }
    property Component picker: Component {
        ImagePicker {
            onPicked: path => {
                WallpaperSettings.useImage(path);
                Extensions.openPage("");
            }
        }
    }
}
