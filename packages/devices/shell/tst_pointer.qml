// The mice and touchpads in the compositor's terms (pointer.js), run by
// qmltestrunner.
import QtQuick
import QtTest
import "pointer.js" as Pointer

TestCase {
    name: "Pointer"

    readonly property var laptop: ["ELAN0670:00 04F3:3150 Mouse", "ELAN0670:00 04F3:3150 Touchpad",
        "TPPS/2 Elan TrackPoint", "Logitech USB Receiver Mouse", "ydotoold virtual device"]

    function quote(text) {
        return JSON.stringify(text);
    }

    function test_touchpads_are_named_so() {
        compare(Pointer.touchpads(laptop), ["ELAN0670:00 04F3:3150 Touchpad"]);
    }

    function test_a_mouse_is_one_plugged_in_not_the_touchpads_own_or_a_stick() {
        compare(Pointer.mice(laptop), ["Logitech USB Receiver Mouse"]);
        compare(Pointer.mice(laptop.filter(n => !/Logitech/.test(n))), []);
    }

    function test_the_primary_button_is_the_right_one_for_left_hands() {
        const s = { primaryButton: "Right", mouseSpeed: 0, mouseNaturalScroll: false, tapToClick: true, touchpadNaturalScroll: true };
        verify(Pointer.config(s).includes("left_handed = true"));
        s.primaryButton = "Left";
        verify(Pointer.config(s).includes("left_handed = false"));
        verify(Pointer.config(s).includes("tap_to_click = true"));
        verify(Pointer.config(s).includes("sensitivity = 0.00"));
    }

    function test_a_touchpad_turns_off_while_a_mouse_is_plugged_in_only_if_asked() {
        const pads = ["Pad"];
        compare(Pointer.devices(pads, ["Mouse"], 0.5, true, quote), 'hl.device({ name = "Pad", sensitivity = 0.50, enabled = true })');
        compare(Pointer.devices(pads, ["Mouse"], 0.5, false, quote), 'hl.device({ name = "Pad", sensitivity = 0.50, enabled = false })');
        compare(Pointer.devices(pads, [], 0.5, false, quote), 'hl.device({ name = "Pad", sensitivity = 0.50, enabled = true })');
        compare(Pointer.devices([], ["Mouse"], 0, false, quote), "");
    }
}
