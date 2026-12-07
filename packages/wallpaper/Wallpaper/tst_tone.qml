// Which marks read on a wallpaper's edges (tone.js), run with qmltestrunner.
import QtQuick
import QtTest
import "tone.js" as Tone

TestCase {
    name: "Tone"

    function test_luminance_runs_from_black_to_white() {
        compare(Tone.luminance(0, 0, 0), 0);
        fuzzyCompare(Tone.luminance(1, 1, 1), 1, 1e-9);
    }

    function test_a_light_sky_over_dark_ground() {
        const found = Tone.lightEdges({ Top: 0.86, Bottom: 0.01 }, 0.02, 0.8);
        verify(found.Top);
        verify(!found.Bottom);
    }

    function test_middle_grey_takes_the_marks_that_read_better() {
        // Between ink (0.02) and light grey (0.8), dark reads better from
        // about 0.19 up.
        verify(Tone.lightEdges({ Top: 0.4 }, 0.02, 0.8).Top);
        verify(!Tone.lightEdges({ Top: 0.08 }, 0.02, 0.8).Top);
    }

    function test_a_wallpaper_is_light_by_the_mean_of_its_edges() {
        verify(Tone.isLight({ Top: 0.9, Bottom: 0.3, Left: 0.6, Right: 0.6 }, 0.02, 0.8));
        verify(!Tone.isLight({ Top: 0.4, Bottom: 0.01, Left: 0.05, Right: 0.05 }, 0.02, 0.8));
    }

    function test_an_unmeasured_wallpaper_is_dark() {
        verify(!Tone.isLight({}, 0.02, 0.8));
    }
}
