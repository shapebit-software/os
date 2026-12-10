.pragma library
// The displays' choices (Displays.qml). Pure, so that tst_displays.qml checks
// it.

// The scales a display of width × height pixels can take, near 100%, 125%,
// 150%, 175%, and 200%: the compositor takes a scale only in 120ths at which
// both sides come to whole pixels, and otherwise picks another. Each is the
// nearest such scale within a tenth, and none within a tenth of one before
// it, so that two choices never look the same; the current one is among
// them.
function scales(width, height, current) {
    const fits = k => (width * 120) % k === 0 && (height * 120) % k === 0;
    const result = [];
    for (const wanted of [1, 1.25, 1.5, 1.75, 2]) {
        let best = 0;
        for (let k = Math.round(wanted * 120) - 12; k <= Math.round(wanted * 120) + 12; k++) {
            if (k > 0 && fits(k) && (!best || Math.abs(k / 120 - wanted) < Math.abs(best - wanted)))
                best = k / 120;
        }
        if (best && !result.some(s => Math.abs(s - best) < 0.1))
            result.push(best);
    }
    if (current && !result.some(s => Math.abs(s - current) < 0.005))
        result.push(current);
    return result.sort((a, b) => a - b);
}

// A scale as Settings shows it, such as "125%".
function percent(scale) {
    return `${Math.round(scale * 100)}%`;
}

// The ways a display can stand, by the compositor's transform: its top at
// the top, at the left, at the bottom, or at the right.
// Marked for lupdate; Settings translates the names (extension.qml).
var rotations = [[QT_TRANSLATE_NOOP("displays", "Landscape"), 0], [QT_TRANSLATE_NOOP("displays", "Portrait"), 1],
                 [QT_TRANSLATE_NOOP("displays", "Landscape, upside down"), 2], [QT_TRANSLATE_NOOP("displays", "Portrait, upside down"), 3]];
