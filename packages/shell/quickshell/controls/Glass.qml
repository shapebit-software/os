// The glass of the dock's items: a pane over the wallpaper, lit while `lit`
// (roles, its bar's: Theme.onWallpaper). Over a dark wallpaper, a faint light
// pane with a soft shadow; over a light one, frosted white with a thin ring,
// since a faint pane does not show there and a shadow reads as a smudge.
// Following the appearance (Theme.barsFollowAppearance), the theme's own
// glass, as a popover's, with a ring and a shadow, which reads on any
// wallpaper.
import QtQuick
import Themes
import QtQuick.Effects
import qs.services

Item {
    id: glass

    property bool lit
    property Roles roles: Theme.onWallpaper(glass)
    property alias color: pane.color

    RectangularShadow {
        anchors.fill: parent
        visible: Theme.barsFollowAppearance || glass.roles !== Theme.overLight
        offset.y: 6
        blur: 16
        radius: pane.radius
        color: Theme.tint(glass.roles.shade, 0.3)
    }
    Rectangle {
        id: pane

        readonly property bool own: Theme.barsFollowAppearance
        readonly property bool frosted: !own && glass.roles === Theme.overLight

        anchors.fill: parent
        radius: Theme.rounded ? 2.5 : 0
        color: own ? (glass.lit ? Qt.tint(glass.roles.surface, glass.roles.fill) : glass.roles.surface)
            : Theme.tint(glass.roles.sheen, frosted ? (glass.lit ? 0.8 : 0.55) : glass.lit ? 0.3 : 0.14)
        border.width: own || frosted ? 1 : 0
        border.color: glass.roles.line
    }
}
