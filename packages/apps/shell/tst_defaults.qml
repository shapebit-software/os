// The apps that open each kind by default (defaults.js), run by
// qmltestrunner.
import QtQuick
import QtTest
import "defaults.js" as Defaults

TestCase {
    name: "Defaults"

    function test_each_type_has_its_default_and_the_apps_that_can_open_it() {
        const text = "--- application/pdf\nDefault application for “application/pdf”: org.gnome.Papers.desktop\n"
            + "Registered applications:\n\torg.gnome.Papers.desktop\n\torg.kde.okular.desktop\n"
            + "Recommended applications:\n\torg.gnome.Papers.desktop\n"
            + "--- x-scheme-handler/mailto\nNo default applications for “x-scheme-handler/mailto”\n";
        compare(Defaults.parse(text), {
            "application/pdf": { current: "org.gnome.Papers", apps: ["org.gnome.Papers", "org.kde.okular"] },
            "x-scheme-handler/mailto": { current: "", apps: [] },
        });
    }

    function test_every_kind_has_types() {
        for (const kind of Defaults.kinds)
            verify(kind.types.length > 0, kind.name);
    }
}
