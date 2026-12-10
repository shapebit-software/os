// The colors, the fonts, and the sizes that every part of the shell shares.
// The colors are roles of themes, which Themes, the QML module of the
// desktop's themes, reads (packages/themes); no other file of the shell names
// a color (packages/themes/test_themes.py).
pragma Singleton
import QtQuick
import ShapeBit.Themes
import qs.services

QtObject {
    // The fonts' roles (packages/fonts), as fontconfig finds them when the
    // shell starts; the fonts extension sets the families chosen in
    // Settings, so that a change shows at once.
    property string font: "system-ui"
    property string mono: "monospace"

    // The appearance (Settings.appearance): "Light", "Dark", or "Automatic",
    // by how light the wallpaper is: lightWallpaper, which the wallpaper
    // extension sets where dark text reads better over it. Without it, the
    // night behind is dark.
    property bool lightWallpaper: false
    readonly property bool darkAppearance: Settings.appearance === "Dark"
        || Settings.appearance !== "Light" && !lightWallpaper

    // The themes: the person's choices for the light appearance and for the
    // dark one (Settings.lightTheme, darkTheme), each ShapeBit's of its kind
    // where the chosen one is gone or of the other kind; and night, the dark
    // glass of dialogs, maps, and the lock screen.
    function themeOf(id: string, kind: string): var {
        const theme = Themes.named(id, "shapebit-" + kind);
        return theme && theme.kind === kind ? theme : Themes.named("shapebit-" + kind, "");
    }
    // With Increase contrast, ShapeBit's themes with more contrast stand in
    // for the chosen ones (Settings.increaseContrast).
    readonly property var lightTheme: Settings.increaseContrast ? Themes.named("shapebit-contrast-light", "shapebit-light")
        : themeOf(Settings.lightTheme, "light")
    readonly property var darkTheme: Settings.increaseContrast ? Themes.named("shapebit-contrast-dark", "shapebit-dark")
        : themeOf(Settings.darkTheme, "dark")
    readonly property var nightTheme: Themes.named("shapebit-night")
    // A theme shown for a moment in place of the chosen one, such as the one
    // under the pointer in Settings' Themes, or null; apps keep the
    // appearance's color scheme meanwhile.
    property var previewTheme: null
    readonly property var theme: previewTheme ?? (darkAppearance ? darkTheme : lightTheme)
    // Whether what is shown is dark: the appearance's, or the previewed theme's.
    readonly property bool darkShown: theme.kind === "dark"

    // The accent (Settings.accent): fills with light text on them, a tint
    // for what is selected, pale or deep by what is shown, text on dark
    // surfaces, and text on the windows and popovers, by what is shown.
    readonly property color accent: Themes.accent(Settings.accent, Settings.accentHue)
    readonly property color accentSoft: Themes.accentSoft(Settings.accent, Settings.accentHue, darkShown)
    readonly property color accentInk: Themes.accentInk(Settings.accent, Settings.accentHue)
    readonly property color accentText: darkShown ? accentInk : accent
    // The accents to choose from, by name, and any accent, such as a custom
    // one by its hue.
    readonly property var accents: Object.keys(Themes.accents)
    function accentOf(name: string, hue: real): color {
        return Themes.accent(name, hue);
    }

    // The windows, such as Settings, light or dark by the appearance.
    readonly property Roles scheme: theme.window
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
    readonly property Roles nightGlass: nightTheme.window

    // What the shell draws over the wallpaper, such as the bars' items and
    // the dock's glass, by each bar's colors (Settings.bars): by the
    // "Wallpaper", dark marks of
    // the light theme over a light wallpaper and light ones of the dark theme
    // over a dark one (overLight, overDark), along each edge by how light it
    // is: the wallpaper extension measures it into lightEdges: { Top, Bottom,
    // Left, Right }, each true where it is light, and without it the night
    // behind is dark; or the "Theme"'s, the shown theme's, always "Light", the
    // light theme's, or always "Dark", the dark theme's.
    readonly property Roles overLight: (previewTheme?.kind === "light" ? previewTheme : lightTheme).bar
    readonly property Roles overDark: (previewTheme?.kind === "dark" ? previewTheme : darkTheme).bar
    property var lightEdges: ({})
    // A bar's roles by its colors ("Theme", "Light", "Dark"), or null by the
    // wallpaper.
    function chosen(colors: string): Roles {
        return colors === "Theme" ? theme.bar : colors === "Light" ? overLight : colors === "Dark" ? overDark : null;
    }
    // The roles along an edge, under a bar's fill ("None", "Glass", "Solid")
    // and by its colors: by the wallpaper, a fill of its own is dark.
    function over(edge: string, fill: string, colors: string): Roles {
        const roles = chosen(colors);
        if (roles)
            return roles;
        if (fill === "Solid" || fill === "Glass")
            return overDark;
        return lightEdges[edge] === true ? overLight : overDark;
    }
    // The roles of what an item is drawn on: those of the bar it is on
    // (BarItem.wallpaperRoles), or those of no bar: over a dark wallpaper,
    // or the shown theme's following the appearance.
    // Any item may be on one, so it is untyped.
    function onWallpaper(item: var): Roles {
        for (let at = item; at; at = at.parent) {
            if (at.wallpaperRoles)
                return at.wallpaperRoles;
        }
        return over("", "None", "Wallpaper");
    }
    // Whether an item's bar has colors of its own, not by the wallpaper
    // (ShellBar.barColors): its glass is then a theme's.
    function ownColors(item: var): bool {
        for (let at = item; at; at = at.parent) {
            if (at.barColors !== undefined)
                return at.barColors !== "Wallpaper";
        }
        return false;
    }
    // A role's color at an opacity, times its own, such as a shade that is
    // lighter over a light wallpaper.
    function tint(base: color, alpha: real): color {
        return Qt.alpha(base, base.a * alpha);
    }

    // Text on what is dark, such as the dark glass of dialogs and the lock
    // screen, and the brightest marks there, such as icons.
    readonly property color text: nightGlass.textBody
    readonly property color textBright: nightGlass.textBright
    readonly property color textOnDark: nightGlass.textStrong
    // A band's fill, as its bar's record says (Settings.bars): "Glass", which
    // the compositor blurs what shows through, "Solid", or "None", in the
    // dark theme's colors by the wallpaper, or those its colors choose.
    function barFill(fill: string, colors: string): color {
        const roles = chosen(colors) ?? overDark;
        return fill === "Solid" ? roles.barSolid : fill === "Glass" ? roles.barGlass : "transparent";
    }
    // The background behind the wallpaper, the same as the boot splash's.
    readonly property color night: nightGlass.background
    // What covers the screen the moment it locks, before the lock screen.
    readonly property color blackout: nightGlass.blackout

    // Popovers, the panels that open from the bars, light or dark by the
    // appearance (the theme's popover): glass from top to bottom
    // with a thin ring and a light along its top edge, its text, from the
    // most to the least prominent, and a veil for tiles, fields, and what is
    // under the pointer.
    readonly property Roles popover: theme.popover
    readonly property color popoverTop: solid ? Qt.alpha(popover.glassTop, 1) : popover.glassTop
    readonly property color popoverBottom: solid ? Qt.alpha(popover.glassBottom, 1) : popover.glassBottom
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
        return Qt.alpha(popover.scrim, alpha);
    }
    // The capture panel's fill, its tracks, and what cannot be used yet.
    readonly property color paneFill: popover.surface
    readonly property color paneTrack: popover.fill
    readonly property color paneDisabled: popover.disabled

    // White over what is dark: lines, fills, and what is under the pointer.
    function sheen(alpha: real): color {
        return Qt.alpha(nightGlass.sheen, alpha);
    }
    // What dims the screen behind a dialog or a capture.
    function scrim(alpha: real): color {
        return Qt.alpha(nightGlass.scrim, alpha);
    }
    // Dark violet glass over the backdrop or the wallpaper.
    function glass(alpha: real): color {
        return Qt.alpha(nightGlass.surface, alpha);
    }
    // Near black under glass that the compositor blurs.
    function shade(alpha: real): color {
        return Qt.alpha(nightGlass.shade, alpha);
    }
    // Controls that float over windows, such as leaving full screen.
    function hud(alpha: real): color {
        return Qt.alpha(nightGlass.hud, alpha);
    }
    // Shadows under popovers, pills, and handles.
    function shadow(alpha: real): color {
        return Qt.alpha(popover.shadow, alpha);
    }
    // Light marks over the dark workspace maps, by how bright.
    readonly property color mapLight: nightGlass.mapLight
    readonly property color mapMid: nightGlass.mapMid
    readonly property color mapDim: nightGlass.mapDim
    readonly property color mapGlow: nightGlass.mapGlow

    // Warnings: lines and areas on dark, such as muted devices; fills behind
    // light text; and the recording button.
    readonly property color danger: Themes.signals.danger
    readonly property color dangerFill: Themes.signals.dangerFill
    readonly property color record: Themes.signals.record
    // The pens that mark up a screenshot; the last but one is also the text
    // on the light pens.
    readonly property var pens: Themes.pens
    readonly property color penInk: Themes.pens[3]

    // Settings > Accessibility. Glass hides what is behind it, and bands
    // have a fill of their own (Settings.reduceTransparency).
    readonly property bool solid: Settings.reduceTransparency
    // How much larger text is (Settings.textSize), and a size in pixels by
    // it: every text of the shell takes its size from fontSize().
    readonly property real textScale: Settings.textSizes[Settings.textSize] ?? 1
    function fontSize(pixels: real): int {
        return Math.round(pixels * textScale);
    }
    // How long an animation takes: none with Reduce motion
    // (Settings.reduceMotion), which every animation of the shell asks here.
    function duration(ms: int): int {
        return Settings.reduceMotion ? 0 : ms;
    }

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
        return Themes.oklch(l, c, h, alpha);
    }
}
