// The on-screen keyboard's keys (OnScreenKeyboard.qml), and what pressing
// one types, through wtype, a virtual keyboard: pure functions, which
// tst_keyboard.qml tests. Letters are typed as text, so they come out right
// whatever the keyboard layout; other keys by their names, with the
// modifiers held on the keyboard.
.pragma library

// A key is a string, the text it types, or { key, label, width, mod, layer },
// with key a key's name for wtype, mod a modifier it holds, and layer the
// set of keys it shows. Widths are in keys.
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

// A key as { text, key, label, width, mod, layer }, every field there.
function key(entry) {
    if (typeof entry === "string")
        return { text: entry, key: "", label: entry, width: 1, mod: "", layer: "" };
    return {
        text: "",
        key: entry.key || "",
        label: entry.label !== undefined ? entry.label : entry.key,
        width: entry.width || 1,
        mod: entry.mod || "",
        layer: entry.layer || "",
    };
}

// What a key shows, uppercase while Shift is held.
function shown(k, shift) {
    return k.text && shift ? k.text.toUpperCase() : k.label;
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
            return ["wtype"].concat(press, ["-k", k.text], release);
        return ["wtype", "--", mods.shift ? k.text.toUpperCase() : k.text];
    }
    if (!k.key)
        return null;
    if (mods.shift) {
        press.unshift("-M", "shift");
        release.push("-m", "shift");
    }
    return ["wtype"].concat(press, ["-k", k.key], release);
}

// A name for a screen reader.
var names = { BackSpace: "Backspace", Return: "Enter", space: "Space", Tab: "Tab", Escape: "Escape",
              Left: "Left", Right: "Right", Up: "Up", Down: "Down" };

function spoken(k, shift) {
    if (k.mod)
        return { shift: "Shift", ctrl: "Control", alt: "Alt", logo: "Super" }[k.mod];
    if (k.layer)
        return { letters: "Letters", symbols: "Numbers and symbols", accents: "Accented letters" }[k.layer];
    return k.text ? shown(k, shift) : names[k.key] || k.key;
}
