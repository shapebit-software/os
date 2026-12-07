// The wallpaper of one screen, below every window (Backdrop.qml), which
// says when it shows the next one (WallpaperSettings.shown).
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: surface

    required property ShellScreen modelData

    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "wallpaper"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    Backdrop {
        anchors.fill: parent
        live: true
        // Still while its screen shows a window in full screen.
        moving: WallpaperSettings.motionAllowed && !(Hyprland.monitorFor(surface.modelData)?.activeWorkspace?.hasFullscreen ?? false)
        onShownChanged: if (shown)
            WallpaperSettings.shown = shown
    }
}
