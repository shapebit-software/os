// What Settings > Accessibility tells the compositor (accessibility.js), run
// by qmltestrunner.
import QtQuick
import QtTest
import "accessibility.js" as A11y

TestCase {
    name: "Accessibility"

    function test_zoom_steps_stay_within_the_levels() {
        compare(A11y.zoomStep(2, 1), 3);
        compare(A11y.zoomStep(2, -1), 1.5);
        compare(A11y.zoomStep(8, 1), 8);
        compare(A11y.zoomStep(1.5, -1), 1.5);
        // A level between steps goes to the next one either way.
        compare(A11y.zoomStep(2.5, 1), 3);
        compare(A11y.zoomStep(2.5, -1), 2);
    }

    function test_a_slider_goes_through_the_levels() {
        compare(A11y.along(A11y.keyDelays, 150), 0);
        compare(A11y.along(A11y.keyDelays, 1200), 1);
        compare(A11y.between(A11y.keyDelays, 0.5), 500);
        compare(A11y.between(A11y.keyDelays, 7), 1200);
    }

    function test_every_filter_but_none_has_a_shader() {
        compare(A11y.filterPath("/f", "None"), "");
        compare(A11y.filterPath("/f", "Grayscale"), "/f/grayscale.frag");
        compare(A11y.filterPath("/f", "Unknown"), "");
    }

    function test_zoom_off_is_a_factor_of_one_and_no_filter_is_an_empty_shader() {
        compare(A11y.compositorConfig(false, 3, ""),
            'function() hl.config({ cursor = { zoom_factor = 1 }, decoration = { screen_shader = "" } }) end');
        verify(A11y.compositorConfig(true, 3, "/f/inverted.frag").includes("zoom_factor = 3"));
    }

    function test_keys_off_have_no_delays() {
        compare(A11y.keysConfig(false, false, 300, true, 500),
            "function() if hl.plugin.accessibility then hl.plugin.accessibility.keys({ sticky = false, slow = 0, bounce = 500 }) end end");
    }

    function test_dwell_off_is_no_time() {
        verify(A11y.pointerConfig(true, false, 1200).includes("accessibility.mouseKeys(true); accessibility.dwell(0)"));
        verify(A11y.pointerConfig(false, true, 900).includes("accessibility.dwell(900)"));
    }

    function test_the_compositors_events_are_read() {
        compare(A11y.compositorEvent("dwell 0.50 120 340"), { kind: "dwell", progress: 0.5, x: 120, y: 340 });
        compare(A11y.compositorEvent("bell"), { kind: "bell" });
        compare(A11y.compositorEvent("layout 1 columns"), null);
    }

    function test_seconds_read_as_people_say_them() {
        compare(A11y.seconds(10), "10 s");
        compare(A11y.seconds(60), "1 min");
    }
}
