// The wallpaper of one screen, below every window (Backdrop.qml), which
// says when it shows the next one (WallpaperSettings.shown).
import QtQuick
import Quickshell
import Quickshell.Wayland
import Wallpaper as Backgrounds

PanelWindow {
    required property ShellScreen modelData

    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    // A picture of one's own, measured once, below the wallpaper, which
    // covers it.
    Backgrounds.Tone {
        source: WallpaperSettings.unmeasured ? Backgrounds.Presets.url(WallpaperSettings.own).toString() : ""
        onMeasured: (source, luminances) => WallpaperSettings.keepTone(source, luminances)
    }
    Backdrop {
        anchors.fill: parent
        onShownChanged: if (shown)
            WallpaperSettings.shown = shown
    }
}
