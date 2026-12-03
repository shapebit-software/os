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
}
