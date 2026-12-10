// What the capture overlay picks (selection.js), run by qmltestrunner.
import QtQuick
import QtTest
import "selection.js" as Selection

TestCase {
    name: "Selection"

    readonly property rect whole: Qt.rect(0, 0, 1920, 1080)
    readonly property rect none: Qt.rect(0, 0, 0, 0)
    readonly property var windows: [
        { address: "0xa", rect: Qt.rect(100, 100, 400, 300) },
        { address: "0xb", rect: Qt.rect(600, 100, 400, 300) },
    ]

    function test_what_lights_up() {
        const area = Qt.rect(10, 10, 50, 50), picked = Qt.rect(1, 2, 3, 4), hovered = Qt.rect(5, 6, 7, 8);
        compare(Selection.lit(true, area, true, "Area", whole, picked, hovered), area);
        compare(Selection.lit(false, area, false, "Area", whole, picked, hovered), none);
        compare(Selection.lit(false, area, true, "Screen", whole, picked, hovered), whole);
        compare(Selection.lit(false, area, true, "Window", whole, none, hovered), hovered);
        compare(Selection.lit(false, area, true, "Window", whole, picked, hovered), picked);
        compare(Selection.lit(false, area, true, "Area", whole, picked, hovered), picked);
    }

    function test_the_window_at_a_point() {
        compare(Selection.windowAt(windows, 100, 100).address, "0xa");
        compare(Selection.windowAt(windows, 999, 399).address, "0xb");
        compare(Selection.windowAt(windows, 500, 200), null);
        compare(Selection.windowAt(windows, 1000, 200), null);
    }

    function test_a_point_inside_a_selection() {
        verify(Selection.inside(Qt.rect(10, 10, 20, 20), 10, 29));
        verify(!Selection.inside(Qt.rect(10, 10, 20, 20), 30, 15));
        verify(!Selection.inside(none, 0, 0));
    }

    function test_a_drag_draws_from_either_corner() {
        compare(Selection.drawn(Qt.point(50, 60), 10, 100), Qt.rect(10, 60, 40, 40));
        compare(Selection.drawn(Qt.point(10, 20), 30, 50), Qt.rect(10, 20, 20, 30));
    }

    function test_a_moved_selection_stays_on_the_screen() {
        compare(Selection.bounded(Qt.rect(-20, 1000, 100, 200), 1920, 1080), Qt.rect(0, 880, 100, 200));
        compare(Selection.bounded(Qt.rect(1900, -5, 100, 50), 1920, 1080), Qt.rect(1820, 0, 100, 50));
        compare(Selection.bounded(Qt.rect(0, 0, 3000, 50), 1920, 1080), Qt.rect(0, 0, 1920, 50));
    }

    function test_a_corner_resizes_and_the_opposite_one_stays() {
        const from = Qt.rect(100, 100, 200, 100);
        compare(Selection.resized(from, [1, 1], 50, 20), Qt.rect(100, 100, 250, 120));
        compare(Selection.resized(from, [0, 0], -10, -10), Qt.rect(90, 90, 210, 110));
        compare(Selection.resized(from, [1, 0], 0, 30), Qt.rect(100, 130, 200, 70));
        // Past the opposite corner, it turns over.
        compare(Selection.resized(from, [1, 1], -250, 0), Qt.rect(50, 100, 50, 100));
    }

    function test_a_selection_too_small_is_not_taken() {
        verify(Selection.big(Qt.rect(0, 0, 4, 4)));
        verify(!Selection.big(Qt.rect(0, 0, 3, 100)));
    }
}
