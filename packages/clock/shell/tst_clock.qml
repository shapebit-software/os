// The clock's patterns (clock.js), run by qmltestrunner.
import QtQuick
import QtTest
import "clock.js" as Clock

TestCase {
    name: "Clock"

    function test_the_day_has_the_weekday_and_the_date_as_the_region_writes_it() {
        compare(Clock.datePattern("US", true, true), "ddd MMM d");
        compare(Clock.datePattern("UK", true, true), "ddd d MMM");
        compare(Clock.datePattern("EU", true, true), "ddd d.M.");
    }

    function test_the_formats_say_how_the_bar_writes_a_date() {
        compare(Clock.regionOf("en_US", "M/d/yy"), "US");
        compare(Clock.regionOf("en_GB", "dd/MM/yyyy"), "UK");
        compare(Clock.regionOf("de_DE", "dd.MM.yy"), "EU");
        compare(Clock.regionOf("pl_PL", "dd.MM.yyyy"), "EU");
        compare(Clock.regionOf("fr_FR", "dd/MM/yyyy"), "UK");
    }

    function test_the_weekday_and_the_date_can_each_be_left_out() {
        compare(Clock.datePattern("UK", false, true), "d MMM");
        compare(Clock.datePattern("UK", true, false), "ddd");
        compare(Clock.datePattern("UK", false, false), "");
    }

    function test_the_time_has_seconds_only_when_asked() {
        compare(Clock.timePattern("24-hour", false), "hh:mm");
        compare(Clock.timePattern("24-hour", true), "hh:mm:ss");
        compare(Clock.timePattern("12-hour", false), "h:mm AP");
        compare(Clock.timePattern("12-hour", true), "h:mm:ss AP");
    }
}
