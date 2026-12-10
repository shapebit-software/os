// The root of every item on a bar (ShellItem.qml; Extension.qml's items):
// the shell gives it the bar it is on, whether it is half size, and its size
// across the bar. A button is a BarButton, which is one of these.
import QtQuick
import ShapeBit.Themes
import qs.services

Item {
    id: item

    Accessible.name: label

    // The ShellBar it is on: its edge, whether it is vertical or floats
    // (dock), its screen (modelData), and where an item of it is (place).
    property var bar: null
    // Its id among the items (Shell.records), for one component that draws
    // several, such as those of the person's own extensions.
    property string itemId
    property bool half
    // Its name, as its extension gives it (Extension.qml's items' label),
    // which a screen reader says; one that shows a value says it too, such
    // as the clock's time, with Accessible.description.
    readonly property string label: Extensions.items[itemId]?.label ?? itemId
    property int size: 30
    // On glass of its own, as on a bar that floats.
    property bool tile: bar?.dock ?? false
    readonly property bool vertical: bar?.vertical ?? false
    // The roles of its text and icons, over the wallpaper or its bar's fill
    // (ShellBar.wallpaperRoles), which its Icons take (Theme.onWallpaper).
    readonly property Roles wallpaperRoles: bar?.wallpaperRoles ?? Theme.over("", "None", "Wallpaper")
    // Its bar's colors (ShellBar.barColors), which its glass takes
    // (Theme.ownColors): it is not in the bar's
    // window by its parents.
    readonly property string barColors: bar?.barColors ?? "Wallpaper"
    readonly property string screenName: bar?.modelData?.name ?? ""

    // Whether a panel is open on this item's screen.
    function isOpen(panel: string): bool {
        return Shell.isOpen(panel, screenName);
    }

    // Opens a panel beside this item, or closes it.
    function toggle(panel: string) {
        bar?.open(panel, item);
    }
}
