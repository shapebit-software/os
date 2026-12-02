// The colors, the fonts, and the sizes that every part of the shell shares.
// The colors are roles taken from Colors, the QML module of the system's colors
// (packages/colors/colors.toml); no other file of the shell names
// a color (packages/colors/tests/test_colors.py).
pragma Singleton
import QtQuick
import Colors
import qs.services

QtObject {
    readonly property string font: "Instrument Sans"
    readonly property string mono: "JetBrains Mono"

    // The appearance (Settings.appearance): "Light", "Dark", or "Automatic",
    // by how light the wallpaper is: lightWallpaper, which the wallpaper
    // extension sets where dark text reads better over it. Without it, the
    // night behind is dark.
    property bool lightWallpaper: false
    readonly property bool darkAppearance: Settings.appearance === "Dark"
        || Settings.appearance !== "Light" && !lightWallpaper

    // The accent (Settings.accent): fills with light text on them, a tint
    // for what is selected, pale or deep by the appearance, text on dark
    // surfaces, and text on the windows and popovers, by the appearance.
    readonly property color accent: Colors.accent(Settings.accent, Settings.accentHue)
    readonly property color accentSoft: Colors.accentSoft(Settings.accent, Settings.accentHue, darkAppearance)
    readonly property color accentInk: Colors.accentInk(Settings.accent, Settings.accentHue)
    readonly property color accentText: darkAppearance ? accentInk : accent
    // The accents to choose from, by name, and any accent, such as a custom
    // one by its hue.
    readonly property var accents: Object.keys(Colors.accents)
    function accentOf(name: string, hue: real): color {
        return Colors.accent(name, hue);
    }

    // The windows, such as Settings, light or dark by the appearance.
    readonly property Roles scheme: darkAppearance ? Colors.dark : Colors.light
    readonly property color background: scheme.background
    readonly property color surface: scheme.surface
    readonly property color surfaceSunken: scheme.surfaceSunken
    readonly property color fill: scheme.fill
    readonly property color hover: scheme.hover
    readonly property color hoverStrong: scheme.hoverStrong
    readonly property color line: scheme.line
    readonly property color lineSoft: scheme.lineSoft
    readonly property color lineStrong: scheme.lineStrong
    readonly property color lineHover: scheme.lineHover
    readonly property color disabled: scheme.disabled
    readonly property color textStrong: scheme.textStrong
    readonly property color textBody: scheme.textBody
    readonly property color textSoft: scheme.textSoft
    readonly property color textMuted: scheme.textMuted
    readonly property color textFaint: scheme.textFaint
    readonly property color dangerInk: scheme.danger
    readonly property color textOnAccent: scheme.textOnAccent

    // The lock screen's glass over the backdrop, as on the login screen.
    readonly property Roles nightGlass: Colors.glass

    // What is drawn straight on the wallpaper, such as the bars' items with
    // no fill and the dock's glass: light marks over a dark wallpaper and dark
    // ones over a light one (Colors.overDark, overLight), always by how light
    // the wallpaper is along each edge, so that they read whatever the
    // appearance: the wallpaper extension measures it into lightEdges: { Top,
    // Bottom, Left, Right }, each true where it is light. Without it, the
    // night behind is dark.
    readonly property Roles overDark: Colors.overDark
    readonly property Roles overLight: Colors.overLight
    property var lightEdges: ({})
    // The roles along an edge, under a bar's fill ("None", "Glass", "Solid"):
    // a fill of its own is dark.
    function over(edge: string, fill: string): Roles {
        if (fill === "Solid" || fill === "Glass")
            return overDark;
        return lightEdges[edge] === true ? overLight : overDark;
    }
    // The roles of what an item is drawn on: those of the bar it is on
    // (BarItem.wallpaperRoles), or over a dark wallpaper.
    // Any item may be on one, so it is untyped.
    function onWallpaper(item: var): Roles {
        for (let at = item; at; at = at.parent) {
            if (at.wallpaperRoles)
                return at.wallpaperRoles;
        }
        return overDark;
    }
    // A role's color at an opacity, times its own, such as a shade that is
    // lighter over a light wallpaper.
    function tint(base: color, alpha: real): color {
        return Qt.alpha(base, base.a * alpha);
    }

    // Text on what is dark, such as the dark glass of dialogs and the lock
    // screen, and the brightest marks there, such as icons.
    readonly property color text: Colors.grey150
    readonly property color textBright: Colors.grey50
    readonly property color textOnDark: Colors.grey0
    // A band's fill, as its bar's record says (Settings.bars): "Glass", which
    // the compositor blurs what shows through, "Solid", or "None".
    function barFill(fill: string): color {
        return fill === "Solid" ? Colors.nightBar : fill === "Glass" ? Qt.alpha(Colors.nightBarGlass, 0.5) : "transparent";
    }
    // The background behind the wallpaper, the same as the boot splash's.
    readonly property color night: Colors.night
    // What covers the screen the moment it locks, before the lock screen.
    readonly property color blackout: Colors.black

    // Popovers, the panels that open from the bars, light or dark by the
    // appearance (Colors.popoverLight, popoverDark): glass from top to bottom
    // with a thin ring and a light along its top edge, its text, from the
    // most to the least prominent, and a veil for tiles, fields, and what is
    // under the pointer.
    readonly property Roles popover: darkAppearance ? Colors.popoverDark : Colors.popoverLight
    readonly property color popoverTop: popover.glassTop
    readonly property color popoverBottom: popover.glassBottom
    readonly property color popoverRing: popover.line
    readonly property color popoverHover: popover.hover
    readonly property color popoverEdge: popover.sheen
    readonly property color ink: popover.textStrong
    readonly property color inkSoft: popover.textBody
    readonly property color inkMuted: popover.textMuted
    readonly property color inkFaint: popover.textFaint
    function veil(alpha: real): color {
        return Qt.alpha(popover.veil, alpha);
    }
    // A dark violet over a popover, behind a panel of its own.
    function inkScrim(alpha: real): color {
        return Qt.alpha(Colors.inkDeep, alpha);
    }
    // The capture panel's fill, its tracks, and what cannot be used yet.
    readonly property color paneFill: popover.surface
    readonly property color paneTrack: popover.fill
    readonly property color paneDisabled: popover.disabled

    // White over what is dark: lines, fills, and what is under the pointer.
    function sheen(alpha: real): color {
        return Qt.alpha(Colors.grey0, alpha);
    }
    // What dims the screen behind a dialog or a capture.
    function scrim(alpha: real): color {
        return Qt.alpha(Colors.nightScrim, alpha);
    }
    // Dark violet glass over the backdrop or the wallpaper.
    function glass(alpha: real): color {
        return Qt.alpha(Colors.nightGlass, alpha);
    }
    // Near black under glass that the compositor blurs.
    function shade(alpha: real): color {
        return Qt.alpha(Colors.nightShade, alpha);
    }
    // Controls that float over windows, such as leaving full screen.
    function hud(alpha: real): color {
        return Qt.alpha(Colors.nightSlate, alpha);
    }
    // Shadows under popovers, pills, and handles.
    function shadow(alpha: real): color {
        return Qt.alpha(Colors.inkShadow, alpha);
    }
    // Light marks over the dark workspace maps, by how bright.
    readonly property color mapLight: Colors.grey25
    readonly property color mapMid: Colors.grey400
    readonly property color mapDim: Colors.grey500
    readonly property color mapGlow: Colors.grey200

    // Warnings: lines and areas on dark, such as muted devices; fills behind
    // light text; and the recording button.
    readonly property color danger: Colors.red400
    readonly property color dangerFill: Colors.red600
    readonly property color record: Colors.red500
    // The pens that mark up a screenshot; the last but one is also the text
    // on the light pens.
    readonly property var pens: Colors.pens
    readonly property color penInk: Colors.pens[3]

    // The space between tiles, and between tiles and the screen edges; the
    // shell sets the compositor's to the same (Settings.qml).
    readonly property int gap: Settings.gapSize
    readonly property int barHeight: 40
    // The height of the workspace strip at the bottom of the screen.
    readonly property int stripHeight: 60
    // Rounded window corners round the shell's tiles too: tabs, the cells of
    // the maps, and the applications in Apps.
    readonly property bool rounded: Settings.windowCorners === "Rounded"

    // A color from OKLCH, for colors that the person picks, such as the
    // wallpaper's gradient.
    function oklch(l: real, c: real, h: real, alpha: real): color {
        return Colors.oklch(l, c, h, alpha);
    }
}
