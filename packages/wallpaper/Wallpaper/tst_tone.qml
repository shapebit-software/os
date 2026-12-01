// How light a wallpaper is along its edges (tone.js), run with qmltestrunner.
import QtQuick
import QtTest
import "tone.js" as Tone

TestCase {
    name: "Tone"

    // A picture, row by row, of RGBA pixels: `top` over `bottom`.
    function picture(width: int, height: int, top: int, bottom: int): var {
        const data = [];
        for (let y = 0; y < height; y++) {
            const v = y < height / 2 ? top : bottom;
            for (let x = 0; x < width; x++)
                data.push(v, v, v, 255);
        }
        return data;
    }

    function test_luminance_runs_from_black_to_white() {
        compare(Tone.luminance(0, 0, 0), 0);
        fuzzyCompare(Tone.luminance(1, 1, 1), 1, 1e-9);
    }

    function test_edges_are_measured_apart() {
        const found = Tone.edges(picture(20, 20, 255, 0), 20, 20);
        fuzzyCompare(found.Top, 1, 1e-9);
        compare(found.Bottom, 0);
        fuzzyCompare(found.Left, 0.5, 1e-9);
    }

    function test_a_light_sky_over_dark_ground() {
        const found = Tone.lightEdges(Tone.edges(picture(20, 20, 240, 30), 20, 20), 0.02, 0.8);
        verify(found.Top);
        verify(!found.Bottom);
    }

    function test_a_gradient_from_light_to_dark() {
        const found = Tone.gradientEdges([180, [[0, 0.9, 0, 0], [1, 0.2, 0, 0]]]);
        fuzzyCompare(found.Top, Math.pow(0.9, 3), 1e-9);
        fuzzyCompare(found.Bottom, Math.pow(0.2, 3), 1e-9);
        fuzzyCompare(found.Left, Math.pow(0.55, 3), 1e-9);
    }

    function test_a_turned_gradient_reaches_the_sides() {
        const found = Tone.gradientEdges([90, [[0, 0.2, 0, 0], [1, 0.9, 0, 0]]]);
        fuzzyCompare(found.Left, Math.pow(0.2, 3), 1e-9);
        fuzzyCompare(found.Right, Math.pow(0.9, 3), 1e-9);
    }

    function test_middle_grey_takes_the_marks_that_read_better() {
        // Between ink (0.02) and light grey (0.8), dark reads better from
        // about 0.19 up.
        verify(Tone.lightEdges({ Top: 0.4 }, 0.02, 0.8).Top);
        verify(!Tone.lightEdges({ Top: 0.08 }, 0.02, 0.8).Top);
    }
}
