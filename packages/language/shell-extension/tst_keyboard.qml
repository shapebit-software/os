// The keyboard's settings and each window's layout (keyboard.js), run by
// qmltestrunner.
import QtQuick
import QtTest
import "keyboard.js" as Keyboard

TestCase {
    name: "Keyboard"

    function test_the_settings_are_the_compositors() {
        compare(Keyboard.config({ repeatDelay: 600, repeatRate: 25, specialKey: "None" }),
                'function() hl.config({ input = { repeat_delay = 600, repeat_rate = 25, kb_options = "" } }) end');
        verify(Keyboard.config({ repeatDelay: 600, repeatRate: 25, specialKey: "Right Alt" }).includes('kb_options = "compose:ralt"'));
    }

    function test_sliders_go_between_the_ends_and_back() {
        compare(Keyboard.between(Keyboard.delays, 0), 200);
        compare(Keyboard.between(Keyboard.delays, 1), 1000);
        compare(Keyboard.along(Keyboard.delays, 600), 0.5);
        compare(Keyboard.along(Keyboard.rates, 100), 1);
    }

    function test_a_window_keeps_its_layout_and_a_new_one_has_the_first() {
        let memory = Keyboard.remember({}, "0xa", 1);
        compare(Keyboard.layoutOf(memory, "0xa"), 1);
        compare(Keyboard.layoutOf(memory, "0xb"), 0);
        memory = Keyboard.remember(memory, "0xa", -1);
        compare(Keyboard.layoutOf(memory, "0xa"), 0);
        compare(Keyboard.remember(memory, "", 1), memory);
    }

    function test_an_input_method_has_a_layout_in_the_compositor() {
        compare(Keyboard.layoutFor("pl"), "pl");
        compare(Keyboard.layoutFor("pinyin"), "us");
        compare(["us", "ru", "pinyin", "mozc", "hangul"].map(Keyboard.layoutFor), ["us", "ru", "us", "jp", "kr"]);
    }

    function test_fcitx_names_layouts_and_input_methods() {
        compare(Keyboard.fcitxName("us"), "keyboard-us");
        compare(Keyboard.fcitxName("fr(azerty)"), "keyboard-fr-azerty");
        compare(Keyboard.fcitxName("pinyin"), "pinyin");
        compare(Keyboard.fcitxName("mozc"), "mozc");
    }
}
