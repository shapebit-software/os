// The roles that colors play on a kind of surface, each a section of a theme
// (Themes.named): its windows, its popovers, and what is drawn straight on a
// dark or a light wallpaper (window, popover, overDark, overLight). These are
// the names that themes set (format/theme-1.schema.json) and that the parts of
// the desktop read; no part reads a palette's color by name.
import QtQuick

QtObject {
    // Behind everything, and the surfaces on it: raised, such as cards and
    // panels, and sunken, such as sidebars and fields.
    property color background
    property color surface
    property color surfaceSunken
    // Tiles, chips, and tracks; what is under the pointer, and more of it on
    // a sunken surface.
    property color fill
    property color hover
    property color hoverStrong
    // Lines: around surfaces, between rows, around fields, under the
    // pointer, and around what cannot be used.
    property color line
    property color lineSoft
    property color lineStrong
    property color lineHover
    property color disabled
    // Text, from the most to the least prominent.
    property color textStrong
    property color textBright
    property color textBody
    property color textSoft
    property color textMuted
    property color textFaint
    // Warnings as text, and fills behind light text.
    property color danger
    property color dangerFill
    // Text and icons on the accent.
    property color textOnAccent
    // Straight on the wallpaper: what lightens, such as glass, and what
    // darkens, such as shadows, each at the opacity used.
    property color sheen
    property color shade
    // Over what is dark: what dims the screen behind a dialog, controls that
    // float over windows, and what covers the screen the moment it locks.
    property color scrim
    property color hud
    property color blackout
    // Under popovers, pills, and handles.
    property color shadow
    // A bar's own fill: solid, or glass that the compositor blurs.
    property color barSolid
    property color barGlass
    // Light marks over the dark workspace maps, by how bright.
    property color mapLight
    property color mapMid
    property color mapDim
    property color mapGlow
    // A popover's glass, from top to bottom, and the veil over it, at the
    // opacity used, for tiles, fields, and what is under the pointer.
    property color glassTop
    property color glassBottom
    property color veil
}
