// The firmware updates that fwupd lists (firmware.js), run by qmltestrunner.
import QtQuick
import QtTest
import "firmware.js" as Firmware

TestCase {
    name: "Firmware"

    function test_each_device_with_a_release_is_listed_with_its_newest() {
        const json = JSON.stringify({ Devices: [
            { Name: "System Firmware", Releases: [{ Version: "1.2" }, { Version: "1.1" }] },
            { Name: "Touchpad", Releases: [] },
            { Name: "UEFI dbx", Releases: [{ Version: "371" }] }] });
        compare(Firmware.updates(json), [{ name: "System Firmware", version: "1.2" }, { name: "UEFI dbx", version: "371" }]);
    }

    function test_nothing_usable_is_no_update() {
        compare(Firmware.updates(""), []);
        compare(Firmware.updates("No updatable devices"), []);
        compare(Firmware.updates("{}"), []);
    }
}
