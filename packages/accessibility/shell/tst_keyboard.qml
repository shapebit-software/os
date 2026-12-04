// The on-screen keyboard's keys and what they type (keyboard.js), run by
// qmltestrunner.
import QtQuick
import QtTest
import "keyboard.js" as Keys

TestCase {
    name: "Keyboard"

    readonly property var none: ({ shift: false, ctrl: false, alt: false, logo: false })

    function test_letters_are_typed_as_text() {
        compare(Keys.command(Keys.key("a"), none), ["wtype", "--", "a"]);
        compare(Keys.command(Keys.key("ł"), Object.assign({}, none, { shift: true })), ["wtype", "--", "Ł"]);
    }

    function test_a_letter_with_ctrl_is_a_shortcut() {
        compare(Keys.command(Keys.key("c"), Object.assign({}, none, { ctrl: true })),
            ["wtype", "-M", "ctrl", "-k", "c", "-m", "ctrl"]);
    }

    function test_named_keys_go_by_name_with_shift_too() {
        compare(Keys.command(Keys.key({ key: "Tab" }), Object.assign({}, none, { shift: true })),
            ["wtype", "-M", "shift", "-k", "Tab", "-m", "shift"]);
    }

    function test_modifiers_and_layers_type_nothing() {
        compare(Keys.command(Keys.key({ mod: "shift", label: "⇧" }), none), null);
        compare(Keys.command(Keys.key({ layer: "symbols", label: "?123" }), none), null);
    }

    function test_every_layer_has_rows_of_known_keys() {
        for (const name of ["letters", "symbols", "accents"]) {
            verify(Keys.layers[name].length === 4, name);
            for (const row of Keys.layers[name])
                for (const entry of row) {
                    const k = Keys.key(entry);
                    verify(k.text || k.key || k.mod || k.layer, JSON.stringify(entry));
                    if (k.layer)
                        verify(Keys.layers[k.layer] !== undefined, k.layer);
                }
        }
    }

    function test_keys_have_names_to_say() {
        compare(Keys.spoken(Keys.key({ key: "BackSpace", label: "⌫" }), false), "Backspace");
        compare(Keys.spoken(Keys.key("q"), true), "Q");
        compare(Keys.spoken(Keys.key({ mod: "ctrl", label: "Ctrl" }), false), "Control");
    }

    // As the helper gives the Russian layout's first key.
    readonly property var shorti: ({ text: "й", shifted: "Й", code: 24, sym: 0x6ca, shiftedSym: 0x6ea })

    function test_the_letter_rows_are_the_layouts() {
        const rows = [[shorti], [{ text: "ф", shifted: "Ф", code: 38 }], [{ text: "я", shifted: "Я", code: 52 }]];
        const letters = Keys.withLetters(rows).letters;
        compare(letters.length, 4);
        compare(Keys.key(letters[0][0]).text, "й");
        compare(Keys.key(letters[0][1]).key, "BackSpace");
        compare(Keys.key(letters[1][0]).key, "Tab");
        compare(Keys.key(letters[2][0]).mod, "shift");
        // Until the helper answers, the built-in letters.
        compare(Keys.withLetters([]), Keys.layers);
    }

    function test_a_layouts_letter_types_its_shifted_text_and_shortcuts_go_as_latin() {
        const k = Keys.key(shorti);
        compare(Keys.shown(k, true), "Й");
        compare(Keys.command(k, Object.assign({}, none, { shift: true })), ["wtype", "--", "Й"]);
        compare(Keys.command(k, Object.assign({}, none, { ctrl: true })), ["wtype", "-M", "ctrl", "-k", "q", "-m", "ctrl"]);
    }

    function test_keys_go_to_fcitx_as_keysyms_and_codes() {
        compare(Keys.fcitxKey(Keys.key({ text: "n", shifted: "N", code: 57, sym: 0x6e, shiftedSym: 0x4e }), none), "key 110 57 0");
        compare(Keys.fcitxKey(Keys.key(shorti), Object.assign({}, none, { shift: true })), "key 1770 24 1");
        compare(Keys.fcitxKey(Keys.key("1"), none), "key 49 0 0");
        compare(Keys.fcitxKey(Keys.key("中"), none), "key " + (0x1000000 + 0x4e2d) + " 0 0");
        compare(Keys.fcitxKey(Keys.key({ key: "BackSpace" }), none), "key 65288 22 0");
        // Shortcuts and keys that type nothing stay with wtype.
        compare(Keys.fcitxKey(Keys.key("c"), Object.assign({}, none, { ctrl: true })), null);
        compare(Keys.fcitxKey(Keys.key({ mod: "shift" }), none), null);
    }

    function test_the_widest_row_sets_the_size() {
        compare(Keys.widest(Keys.layers.letters), 13.75);
    }
}
