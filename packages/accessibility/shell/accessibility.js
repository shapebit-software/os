// What Settings > Accessibility chooses from, and what the compositor and
// applications are told of it: pure functions, which tst_accessibility.qml
// tests.
.pragma library

// How far zoom magnifies: from 1.5 to 8 times, in steps.
var zoomLevels = [1.5, 2, 3, 4, 6, 8];

// The next zoom level up (by 1) or down (by -1).
function zoomStep(level, by) {
    var i = zoomLevels.indexOf(level);
    if (i < 0)
        i = zoomLevels.findIndex(function (l) { return l > level; }) - (by > 0 ? 1 : 0);
    return zoomLevels[Math.max(0, Math.min(zoomLevels.length - 1, i + by))];
}

// A slider's place, from 0 to 1, along levels, and the level at a place.
function along(levels, value) {
    var i = levels.indexOf(value);
    return i < 0 ? 0 : i / (levels.length - 1);
}

function between(levels, place) {
    return levels[Math.round(Math.max(0, Math.min(1, place)) * (levels.length - 1))];
}

// The color filters by their names in Settings, and the compositor's screen
// shader of each, or none.
var filters = {
    "None": "",
    "Grayscale": "grayscale",
    "Inverted": "inverted",
    "Red-green (protanopia)": "protanopia",
    "Red-green (deuteranopia)": "deuteranopia",
    "Blue-yellow (tritanopia)": "tritanopia",
};
// The names as people read them, for lupdate; Settings translates them.
QT_TRANSLATE_NOOP("filters", "None");
QT_TRANSLATE_NOOP("filters", "Grayscale");
QT_TRANSLATE_NOOP("filters", "Inverted");
QT_TRANSLATE_NOOP("filters", "Red-green (protanopia)");
QT_TRANSLATE_NOOP("filters", "Red-green (deuteranopia)");
QT_TRANSLATE_NOOP("filters", "Blue-yellow (tritanopia)");

function filterPath(folder, name) {
    var file = filters[name] || "";
    return file ? folder + "/" + file + ".frag" : "";
}

// The pointer's sizes, in pixels.
var cursorSizes = { "Default": 24, "Large": 32, "Larger": 48 };

// The delays of slow and bounce keys, and of dwell click, in milliseconds.
var keyDelays = [150, 300, 500, 800, 1200];
var dwellTimes = [600, 900, 1200, 1800, 2500];

// How long notifications' banners stay, in seconds.
var notificationTimes = [5, 10, 30, 60];

// The compositor's settings for zoom and the filter (Lua, hl.config).
function compositorConfig(zoom, level, shader) {
    return "function() hl.config({ cursor = { zoom_factor = " + (zoom ? level : 1)
        + " }, decoration = { screen_shader = " + JSON.stringify(shader) + " } }) end";
}

// The plugin's keys (keys/plugin.cpp): hl.plugin.accessibility.keys.
function keysConfig(sticky, slow, slowDelay, bounce, bounceDelay) {
    return "function() if hl.plugin.accessibility then hl.plugin.accessibility.keys({ sticky = " + !!sticky
        + ", slow = " + (slow ? slowDelay : 0) + ", bounce = " + (bounce ? bounceDelay : 0) + " }) end end";
}

// Mouse keys and dwell click (compositor/compositor.lua's global `accessibility`).
function pointerConfig(mouseKeys, dwell, dwellTime) {
    return "function() if accessibility then accessibility.mouseKeys(" + !!mouseKeys + "); accessibility.dwell("
        + (dwell ? dwellTime : 0) + ") end end";
}

// A custom event of the compositor's (compositor/compositor.lua): "dwell 0.50 X Y", the
// time passed of a dwell click and where the pointer rests, or "bell".
function compositorEvent(data) {
    var parts = data.split(" ");
    if (parts[0] === "dwell" && parts.length === 4)
        return { kind: "dwell", progress: Number(parts[1]), x: Number(parts[2]), y: Number(parts[3]) };
    if (parts[0] === "bell")
        return { kind: "bell" };
    return null;
}

// Seconds as Settings says them.
function seconds(s) {
    return s < 60 ? qsTranslate("accessibility", "%1 s").arg(s) : qsTranslate("accessibility", "%1 min").arg(s / 60);
}
