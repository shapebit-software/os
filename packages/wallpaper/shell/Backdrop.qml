// The person's wallpaper (WallpaperSettings.qml), drawn by the module
// Wallpaper: below every window, and what the extension provides as
// `backdrop`, such as to Settings and the lock screen.
import qs.wallpaper
import Wallpaper as Backgrounds

Backgrounds.Backdrop {
    file: WallpaperSettings.current
    fade: WallpaperSettings.fade
    focusPoint: WallpaperSettings.focusPoint
}
