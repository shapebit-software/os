// The colors, fonts, and sizes every page shares. The colors are the roles on
// dark surfaces, as on the login screen, from Colors: the system's one list of
// colors, which the installer medium carries in Qt's QML folder
// (packages/colors/Colors in the source). Before anyone signs
// in, the accent is the default one.
pragma Singleton
import QtQuick
import Colors

QtObject {
    readonly property color background: Colors.night
    readonly property color panel: Colors.glass.surface
    readonly property color field: Colors.glass.surfaceSunken
    readonly property color border: Colors.glass.line
    readonly property color hover: Colors.glass.hover
    readonly property color selected: Qt.alpha(accent, 0.4)
    readonly property color text: Colors.glass.textStrong
    readonly property color muted: Colors.glass.textMuted
    readonly property color faint: Colors.glass.textFaint
    readonly property color accent: Colors.accent(Colors.defaultAccent, 0)
    readonly property color textOnAccent: Colors.glass.textOnAccent
    // The accent as text, which reads on dark surfaces.
    readonly property color link: Colors.accentInk(Colors.defaultAccent, 0)
    // Errors as text, and fills behind light text, such as Erase.
    readonly property color danger: Colors.glass.danger
    readonly property color dangerFill: Colors.glass.dangerFill
    readonly property color track: Colors.glass.fill

    // Small technical details: identifiers, sizes, times.
    readonly property string mono: "monospace"
    readonly property int small: 11
    readonly property int body: 14
}
