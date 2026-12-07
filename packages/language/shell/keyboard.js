.pragma library
// The keyboard's settings in the compositor's terms, and which layout each
// window has when the person switches for each window (Keyboard.qml). Pure,
// so that tst_keyboard.qml checks it.

// The keys that, pressed and let go, start a special character, such as
// Compose, ', e for é: xkb's options, by what Settings calls them.
var specialKeys = { "None": "", "Caps Lock": "compose:caps", "Menu": "compose:menu", "Right Alt": "compose:ralt" };

// How long a key is held before it repeats, in milliseconds, and how often it
// then repeats, a second; each from a slider's 0 to 1.
var delays = [200, 1000];
var rates = [10, 60];
function between(range, at) {
    return Math.round(range[0] + (range[1] - range[0]) * at);
}
function along(range, value) {
    return Math.max(0, Math.min(1, (value - range[0]) / (range[1] - range[0])));
}

// The settings: { repeatDelay, repeatRate, specialKey }, as the Lua that the
// compositor runs.
function config(s) {
    return `function() hl.config({ input = { repeat_delay = ${s.repeatDelay}, repeat_rate = ${s.repeatRate}, `
        + `kb_options = ${JSON.stringify(specialKeys[s.specialKey] ?? "")} } }) end`;
}

// The layout a window had, by its address, the first for a window not seen.
function layoutOf(memory, window) {
    return memory[window] ?? 0;
}

// The memory with the window's layout, or without the window, layout -1.
function remember(memory, window, layout) {
    const result = Object.assign({}, memory);
    if (layout < 0)
        delete result[window];
    else if (window)
        result[window] = layout;
    return result;
}

// The input methods that Settings offers beside the layouts, by Fcitx5's
// name: the layout the compositor has while one is active, which its keys
// are read in, as the keyboards of the language are printed (Japan's JIS,
// Korea's with its Hangul and Hanja keys), and its language, as the bar
// shows it.
var inputMethods = {
    "pinyin": { layout: "us", language: "zh", name: QT_TRANSLATE_NOOP("Keyboard", "Chinese (Pinyin)") },
    "mozc": { layout: "jp", language: "ja", name: QT_TRANSLATE_NOOP("Keyboard", "Japanese (Mozc)") },
    "hangul": { layout: "kr", language: "ko", name: QT_TRANSLATE_NOOP("Keyboard", "Korean (Hangul)") }
};

// The compositor's layout for a keyboard of the list: the layout itself, or
// an input method's.
function layoutFor(keyboard) {
    return inputMethods[keyboard]?.layout ?? keyboard;
}

// Fcitx5's name for a keyboard of the list: "keyboard-us" for "us",
// "keyboard-fr-azerty" for "fr(azerty)", an input method's own.
function fcitxName(keyboard) {
    if (inputMethods[keyboard])
        return keyboard;
    return "keyboard-" + keyboard.replace(/\((.*)\)$/, "-$1");
}
