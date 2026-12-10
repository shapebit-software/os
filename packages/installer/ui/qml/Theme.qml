// The colors, fonts, and sizes every page shares. The colors are the roles of
// ShapeBit Night, night glass over the backdrop, as on the login screen, from
// Themes, which the installer medium carries in Qt's QML folder
// (packages/themes/qml-library/ShapeBit/Themes in the source). Before anyone signs in, the accent
// is the default one.
pragma Singleton
import QtQuick
import ShapeBit.Themes

QtObject {
    readonly property Roles glass: Themes.named("shapebit-night").window
    readonly property color background: glass.background
    readonly property color panel: glass.surface
    readonly property color field: glass.surfaceSunken
    readonly property color border: glass.line
    readonly property color hover: glass.hover
    readonly property color selected: Qt.alpha(accent, 0.4)
    readonly property color text: glass.textStrong
    readonly property color muted: glass.textMuted
    readonly property color faint: glass.textFaint
    readonly property color accent: Themes.accent(Themes.defaultAccent, 0)
    readonly property color textOnAccent: glass.textOnAccent
    // The accent as text, which reads on dark surfaces.
    readonly property color link: Themes.accentInk(Themes.defaultAccent, 0)
    // Errors as text, and fills behind light text, such as Erase.
    readonly property color danger: glass.danger
    readonly property color dangerFill: glass.dangerFill
    readonly property color track: glass.fill

    // Small technical details: identifiers, sizes, times.
    readonly property string mono: "monospace"
    readonly property int small: 11
    readonly property int body: 14
}
