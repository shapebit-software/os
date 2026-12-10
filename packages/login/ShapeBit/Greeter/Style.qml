// The colors, the font, and the sizes that every part shares, on the login
// screen and the lock screen. The colors are the roles of ShapeBit Night,
// night glass over the backdrop (Themes, /usr/lib64/qt6/qml/ShapeBit/Themes); before
// anyone signs in, the accent is the default one, and the lock screen sets
// the person's.
pragma Singleton
import QtQuick
import ShapeBit.Themes

QtObject {
    readonly property Roles glass: Themes.named("shapebit-night").window

    // Every size: "Large text" in the accessibility menu makes it larger, and
    // the lock screen starts from the person's text size.
    property real unit: 1

    readonly property string font: "system-ui"
    readonly property color text: glass.textStrong
    readonly property color muted: glass.textMuted
    readonly property color faint: glass.textFaint
    property color accent: Themes.accent(Themes.defaultAccent, 0)
    readonly property color danger: glass.danger
    // The boot splash's background, which every step up to the desktop
    // shares (/usr/lib/bootc/kargs.d/30-splash.toml).
    readonly property color night: glass.background
    // Surfaces let the backdrop show through.
    readonly property color field: glass.surfaceSunken
    readonly property color panel: glass.surface
    readonly property color border: glass.line
    readonly property color hover: glass.hover
    // The ring around the picture of who signs in.
    readonly property color ring: Qt.alpha(glass.textStrong, 0.25)
}
