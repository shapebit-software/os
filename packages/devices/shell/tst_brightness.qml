// The external displays and their brightness (brightness.js), run by
// qmltestrunner.
import QtQuick
import QtTest
import "brightness.js" as Brightness

TestCase {
    name: "Brightness"

    function test_displays_that_answer_are_found_by_their_connector() {
        const text = "Display 1\n   I2C bus:  /dev/i2c-6\n   DRM connector:           card1-DP-1\n"
            + "   Monitor:                 DEL:DELL P2419H:5ABCDE\n\n"
            + "Invalid display\n   I2C bus:  /dev/i2c-7\n   DRM connector:           card1-HDMI-A-1\n\n"
            + "Display 2\n   I2C bus:  /dev/i2c-9\n   DRM_connector:           card0-HDMI-A-2\n"
            + "   Monitor:                 GSM:LG ULTRAFINE:\n";
        compare(Brightness.displays(text), [
            { bus: 6, name: "DP-1", model: "DELL P2419H" },
            { bus: 9, name: "HDMI-A-2", model: "LG ULTRAFINE" },
        ]);
    }

    function test_no_display_is_none() {
        compare(Brightness.displays("No displays found.\n"), []);
    }

    function test_levels_are_read_by_bus() {
        compare(Brightness.levels("6 VCP 10 C 50 100\n9 VCP 10 C 30 60\n7 VCP 10 ERR\n"), { "6": 0.5, "9": 0.5 });
    }
}
