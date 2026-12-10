// The person's wallpaper (WallpaperSettings.qml), drawn by the module
// Wallpaper: below every window, and what the extension provides as
// `backdrop`, such as to Settings and the lock screen.
import qs.wallpaper
import ShapeBit.Wallpaper as Backgrounds

Backgrounds.Backdrop {
    file: WallpaperSettings.current
    transition: WallpaperSettings.transition
    focusPoint: WallpaperSettings.focusPoint
    layers: WallpaperSettings.layers
    place: WallpaperSettings.place
    motions: WallpaperSettings.motions
    reduced: WallpaperSettings.reduced
}
