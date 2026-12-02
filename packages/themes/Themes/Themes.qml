// The desktop's colors for QML: the shell, the lock screen, the login screen,
// and the installer import this module, and each one's Theme.qml picks its
// roles from a theme: Themes.named(id). It reads the resolved files
// (format/resolve.py) when it loads, before anything is drawn: palette.json,
// for the accents, the signals, and the pens, and each theme's JSON, beside
// this folder in the source tree, else in /usr/share/desktop/themes. Reading
// them needs QML_XHR_ALLOW_FILE_READ=1 in the environment. It adds what needs
// computing: the accent, from the person's choice, and colors from OKLCH.
pragma Singleton
import QtQuick

QtObject {
    id: themes

    // The folder of the resolved files: this package's in the source tree,
    // where palette.json is beside this module's folder, or the system's.
    readonly property url folder: read(Qt.resolvedUrl("../palette.json")) ? Qt.resolvedUrl("..") : "file:///usr/share/desktop/themes"

    // A file's JSON, or null where there is none.
    function read(url: url): var {
        const request = new XMLHttpRequest();
        try {
            request.open("GET", url, false);
            request.send();
            return request.responseText ? JSON.parse(request.responseText) : null;
        } catch (error) {
            return null;
        }
    }

    readonly property var palette: read(folder + "/palette.json") ?? ({ accents: { presets: {} }, signals: {}, pens: [] })

    // The accents to choose from, by name, as OKLCH lightness, chroma, and
    // hue; the default; a custom one's lightness and chroma; the tint's, on
    // light and on dark surfaces; and the lightness of the accent as text on
    // dark.
    readonly property var accents: palette.accents.presets
    readonly property string defaultAccent: palette.accents.default ?? ""
    readonly property var customAccent: palette.accents.custom
    readonly property var softAccent: palette.accents.soft
    readonly property var softDarkAccent: palette.accents.softDark
    readonly property real inkAccentLightness: palette.accents.ink ?? 0.66
    // Warnings and recording, which no theme changes (palette.toml): danger,
    // dangerFill, and record.
    readonly property var signals: palette.signals
    // The pens that mark up a screenshot.
    readonly property var pens: palette.pens

    // A theme by id, such as "shapebit-light": id, title, kind ("light" or
    // "dark"), and its window, popover, overDark, and overLight, each Roles.
    // One that is not there is ShapeBit Light.
    property var loaded: ({})
    readonly property Component rolesType: Qt.createComponent("Roles.qml")
    function named(id: string): var {
        if (loaded[id])
            return loaded[id];
        const values = read(folder + "/builtin/" + id + ".json");
        if (!values)
            return id === "shapebit-light" ? null : named("shapebit-light");
        const theme = { id: values.id, title: values.title, kind: values.kind };
        for (const section of ["window", "popover", "overDark", "overLight"])
            theme[section] = rolesType.createObject(themes, values[section] ?? {});
        loaded[id] = theme;
        return theme;
    }

    // An accent's lightness, chroma, and hue: a preset by name, or "Custom"
    // with its hue. An unknown name, such as a preset since removed, is the
    // default.
    function accentValues(name: string, hue: real): var {
        return name === "Custom" ? [customAccent[0], customAccent[1], hue]
            : accents[name] ?? accents[defaultAccent];
    }
    // The accent: fills, such as buttons and switches, with light text on them.
    function accent(name: string, hue: real): color {
        const v = accentValues(name, hue);
        return oklch(v[0], v[1], v[2]);
    }
    // A tint of it, for what is selected: pale on light surfaces, deep on
    // dark ones.
    function accentSoft(name: string, hue: real, dark: bool): color {
        const soft = dark ? softDarkAccent : softAccent;
        return oklch(soft[0], soft[1], accentValues(name, hue)[2]);
    }
    // The accent as text on dark surfaces: lighter, so it reads on night. The
    // chroma shrinks only as far as the screen's colors need.
    function accentInk(name: string, hue: real): color {
        const v = accentValues(name, hue);
        let c = v[1];
        while (c > 0 && !inGamut(inkAccentLightness, c, v[2]))
            c -= 0.005;
        return oklch(inkAccentLightness, Math.max(0, c), v[2]);
    }

    // A color from OKLCH: lightness and chroma, 0 to 1 and 0 to about 0.4,
    // hue in degrees, and opacity, 1 if left out. format/resolve.py and the
    // portal compute the same in Python.
    function oklch(l: real, c: real, h: real, alpha: real): color {
        const rgb = linear(l, c, h).map(x => {
            x = Math.min(1, Math.max(0, x));
            return x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(x, 1 / 2.4) - 0.055;
        });
        return Qt.rgba(rgb[0], rgb[1], rgb[2], isNaN(alpha) ? 1 : alpha);
    }
    function inGamut(l: real, c: real, h: real): bool {
        return linear(l, c, h).every(x => x >= -0.0001 && x <= 1.0001);
    }
    // OKLCH as linear sRGB, which may fall outside 0 to 1.
    function linear(l: real, c: real, h: real): var {
        const a = c * Math.cos(h * Math.PI / 180), b = c * Math.sin(h * Math.PI / 180);
        const l_ = Math.pow(l + 0.3963377774 * a + 0.2158037573 * b, 3);
        const m_ = Math.pow(l - 0.1055613458 * a - 0.0638541728 * b, 3);
        const s_ = Math.pow(l - 0.0894841775 * a - 1.2914855480 * b, 3);
        return [4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
            -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
            -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_];
    }
}
