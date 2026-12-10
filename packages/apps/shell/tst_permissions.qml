// What an app was allowed (permissions.js), run by qmltestrunner.
import QtQuick
import QtTest
import "permissions.js" as Permissions

TestCase {
    name: "Permissions"

    function test_the_apps_own_permissions_are_named_and_allowed_or_not() {
        const text = "background\tbackground\torg.example.App\tyes\t0x00\n"
            + "devices\tcamera\torg.example.App\tno\t0x00\n"
            + "notifications\tnotification\torg.example.App\tyes\t0x00\n"
            + "background\tbackground\torg.example.Other\tyes\t0x00\n"
            + "custom\tthing\torg.example.App\t\t0x00\n";
        compare(Permissions.parse(text, "org.example.App"), [
            { table: "background", object: "background", name: "Running in the background", allowed: true },
            { table: "devices", object: "camera", name: "Camera", allowed: false },
            { table: "custom", object: "thing", name: "custom (thing)", allowed: true },
        ]);
    }
}
