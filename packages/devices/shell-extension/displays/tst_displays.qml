// The displays' choices (displays.js), run by qmltestrunner.
import QtQuick
import QtTest
import "displays.js" as Displays

TestCase {
    name: "Displays"

    function test_a_full_hd_display_takes_the_usual_scales_and_two_thirds_for_175() {
        compare(Displays.scales(1920, 1080, 1).map(Displays.percent), ["100%", "125%", "150%", "167%", "200%"]);
    }

    function test_a_display_takes_only_scales_that_come_to_whole_pixels() {
        // 2560 / 1.5 is no whole number: 1.6 takes its place.
        compare(Displays.scales(2560, 1600, 1).map(Displays.percent), ["100%", "125%", "160%", "200%"]);
        for (const scale of Displays.scales(2560, 1600, 1)) {
            compare((2560 / scale) % 1, 0);
            compare((1600 / scale) % 1, 0);
        }
    }

    function test_the_current_scale_is_always_a_choice() {
        verify(Displays.scales(1920, 1080, 1.2).includes(1.2));
    }

    function test_rotations_are_the_compositors_transforms() {
        compare(Displays.rotations.map(r => r[1]), [0, 1, 2, 3]);
    }
}
