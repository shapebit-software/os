// The batteries that can stop charging early (battery.js), run by
// qmltestrunner.
import QtQuick
import QtTest
import "battery.js" as Battery

TestCase {
    name: "Battery"

    function test_only_batteries_that_support_it_are_listed() {
        const text = "/org/freedesktop/UPower/devices/battery_BAT0 u 2 b true b false\n"
            + "/org/freedesktop/UPower/devices/battery_BAT1 u 2 b false b false\n"
            + "/org/freedesktop/UPower/devices/line_power_AC u 1 b false b false\n"
            + "/org/freedesktop/UPower/devices/mouse_hid u 5 b true b true\n";
        compare(Battery.limits(text), [{ path: "/org/freedesktop/UPower/devices/battery_BAT0", enabled: false }]);
    }

    function test_nothing_read_is_none() {
        compare(Battery.limits(""), []);
    }
}
