// The on-screen keyboard's keys (OnScreenKeyboard.qml), and what pressing
// one types, through wtype, a virtual keyboard, or through Fcitx5 while an
// input method is active: pure functions, which tst_keyboard.qml tests.
// Letters are typed as text, so they come out right whatever the keyboard
// layout; other keys by their names, with the modifiers held on the
// keyboard. The letter rows follow the active layout, from the helper
// (on-screen-keyboard/), and these until it answers.
.pragma library

// A key is a string, the text it types, { text, shifted, sym, shiftedSym,
// code }, a letter of the layout as the helper gives it, or { key, label,
// width, mod, layer }, with key a key's name for wtype, mod a modifier it
// holds, and layer the set of keys it shows. Widths are in keys.
var layers = {
    letters: [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", { key: "BackSpace", label: "⌫", width: 1.5 }],
        [{ key: "Tab", label: "Tab", width: 1.25 }, "a", "s", "d", "f", "g", "h", "j", "k", "l", { key: "Return", label: "Enter", width: 1.75 }],
        [{ mod: "shift", label: "⇧", width: 1.5 }, "z", "x", "c", "v", "b", "n", "m", ",", ".", { mod: "shift", label: "⇧", width: 1.5 }],
        [{ layer: "symbols", label: "?123", width: 1.5 }, { mod: "ctrl", label: "Ctrl", width: 1.25 }, { mod: "alt", label: "Alt", width: 1.25 },
         { key: "space", label: "", width: 4.5 }, { layer: "accents", label: "àé", width: 1.25 },
         { key: "Left", label: "←" }, { key: "Up", label: "↑" }, { key: "Down", label: "↓" }, { key: "Right", label: "→" }],
    ],
    symbols: [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", { key: "BackSpace", label: "⌫", width: 1.5 }],
        [{ key: "Escape", label: "Esc", width: 1.25 }, "@", "#", "$", "%", "&", "-", "+", "(", ")", { key: "Return", label: "Enter", width: 1.75 }],
        ["*", "\"", "'", ":", ";", "!", "?", "/", "\\", "=", "_", "[", "]"],
        [{ layer: "letters", label: "abc", width: 1.5 }, "<", ">", "{", "}", { key: "space", label: "", width: 4.5 }, "~", "|", "^", "`"],
    ],
    accents: [
        ["ą", "ć", "ę", "ł", "ń", "ó", "ś", "ź", "ż", { key: "BackSpace", label: "⌫", width: 1.5 }],
        ["à", "á", "â", "ä", "è", "é", "ê", "ë", "ñ", "ç", { key: "Return", label: "Enter", width: 1.5 }],
        ["ì", "í", "ò", "ô", "ö", "ù", "ú", "ü", "ß", "€", "£"],
        [{ layer: "letters", label: "abc", width: 1.5 }, { key: "space", label: "", width: 6 }, "«", "»", "„", "”"],
    ],
};

// The layers with the letter rows of the active layout, from the helper:
// three rows of letters, and the keys around them.
function withLetters(rows) {
    if (!rows || rows.length !== 3 || !rows[0].length)
        return layers;
    var around = layers.letters;
    return {
        letters: [
            rows[0].concat([around[0][around[0].length - 1]]),
            [around[1][0]].concat(rows[1], [around[1][around[1].length - 1]]),
            [around[2][0]].concat(rows[2], [around[2][around[2].length - 1]]),
            around[3],
        ],
        symbols: layers.symbols,
        accents: layers.accents,
    };
}

// The widest row of a layer, in keys, which sets the keys' size.
function widest(layer) {
    return Math.max.apply(null, layer.map(function (row) {
        return row.reduce(function (sum, entry) { return sum + key(entry).width; }, 0);
    }));
}

// A key as { text, shifted, sym, shiftedSym, code, key, label, width, mod,
// layer }, every field there.
function key(entry) {
    if (typeof entry === "string")
        return { text: entry, shifted: entry.toUpperCase(), sym: 0, shiftedSym: 0, code: 0,
                 key: "", label: entry, width: 1, mod: "", layer: "" };
    if (entry.text)
        return { text: entry.text, shifted: entry.shifted || entry.text, sym: entry.sym || 0,
                 shiftedSym: entry.shiftedSym || 0, code: entry.code || 0,
                 key: "", label: entry.text, width: 1, mod: "", layer: "" };
    return {
        text: "",
        shifted: "",
        sym: 0,
        shiftedSym: 0,
        code: 0,
        key: entry.key || "",
        label: entry.label !== undefined ? entry.label : entry.key,
        width: entry.width || 1,
        mod: entry.mod || "",
        layer: entry.layer || "",
    };
}

// What a key shows, its shifted text while Shift is held.
function shown(k, shift) {
    return k.text && shift ? k.shifted : k.label;
}

// The wtype command for a key with the modifiers held, or null for a key
// that types nothing, such as a modifier. Text with Ctrl, Alt, or Super is
// a shortcut, so it goes as the key it is on.
function command(k, mods) {
    var held = ["ctrl", "alt", "logo"].filter(function (m) { return mods[m]; });
    var press = [], release = [];
    held.forEach(function (m) { press.push("-M", m); release.push("-m", m); });
    if (k.text) {
        if (held.length)
            return ["wtype"].concat(press, ["-k", latinAt(k.code) || k.text], release);
        return ["wtype", "--", mods.shift ? k.shifted : k.text];
    }
    if (!k.key)
        return null;
    if (mods.shift) {
        press.unshift("-M", "shift");
        release.push("-m", "shift");
    }
    return ["wtype"].concat(press, ["-k", k.key], release);
}

// Keys by name as Fcitx5 takes them: the keysym and the xkb key code.
var named = { BackSpace: [0xff08, 22], Return: [0xff0d, 36], Tab: [0xff09, 23], Escape: [0xff1b, 9],
              space: [0x20, 65], Left: [0xff51, 113], Up: [0xff52, 111], Right: [0xff53, 114],
              Down: [0xff54, 116] };

// A character's keysym: Latin-1 as itself, the rest as Unicode.
function symOf(text) {
    var point = text.codePointAt(0);
    return point < 0x100 ? point : 0x1000000 + point;
}

// The helper's command that hands a key to Fcitx5 while an input method is
// active, "key SYM CODE STATE", or null for a key that goes through wtype: a
// modifier or layer key, or one pressed with Ctrl, Alt, or Super, a shortcut.
function fcitxKey(k, mods) {
    if (mods.ctrl || mods.alt || mods.logo)
        return null;
    var state = mods.shift ? 1 : 0;
    if (k.text) {
        var text = mods.shift ? k.shifted : k.text;
        var sym = (mods.shift ? k.shiftedSym : k.sym) || symOf(text);
        return "key " + sym + " " + k.code + " " + state;
    }
    var known = named[k.key];
    return known ? "key " + known[0] + " " + known[1] + " " + state : null;
}

// The US layout's letter on a key, by xkb key code, which a shortcut goes as
// whatever the layout: Ctrl+С on a Russian keyboard is Ctrl+C.
var latin = { 24: "qwertyuiop", 38: "asdfghjkl", 52: "zxcvbnm" };
function latinAt(code) {
    for (var start in latin) {
        var at = code - Number(start);
        if (at >= 0 && at < latin[start].length)
            return latin[start][at];
    }
    return "";
}

// A name for a screen reader.
// Marked for lupdate; OnScreenKeyboard.qml translates what spoken() gives.
var names = { BackSpace: QT_TRANSLATE_NOOP("keyboard", "Backspace"), Return: QT_TRANSLATE_NOOP("keyboard", "Enter"),
              space: QT_TRANSLATE_NOOP("keyboard", "Space"), Tab: QT_TRANSLATE_NOOP("keyboard", "Tab"),
              Escape: QT_TRANSLATE_NOOP("keyboard", "Escape"), Left: QT_TRANSLATE_NOOP("keyboard", "Left"),
              Right: QT_TRANSLATE_NOOP("keyboard", "Right"), Up: QT_TRANSLATE_NOOP("keyboard", "Up"),
              Down: QT_TRANSLATE_NOOP("keyboard", "Down") };

function spoken(k, shift) {
    if (k.mod)
        return { shift: QT_TRANSLATE_NOOP("keyboard", "Shift"), ctrl: QT_TRANSLATE_NOOP("keyboard", "Control"),
                 alt: QT_TRANSLATE_NOOP("keyboard", "Alt"), logo: QT_TRANSLATE_NOOP("keyboard", "Super") }[k.mod];
    if (k.layer)
        return { letters: QT_TRANSLATE_NOOP("keyboard", "Letters"), symbols: QT_TRANSLATE_NOOP("keyboard", "Numbers and symbols"),
                 accents: QT_TRANSLATE_NOOP("keyboard", "Accented letters") }[k.layer];
    return k.text ? shown(k, shift) : names[k.key] || k.key;
}
