// The formats as the environment (locales.js), run by qmltestrunner.
import QtQuick
import QtTest
import "locales.js" as Locales

TestCase {
    name: "Locales"

    function test_formats_set_dates_numbers_money_measures_and_paper() {
        const text = Locales.environment("pl_PL.UTF-8");
        for (const category of ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"])
            verify(text.includes(`${category}=pl_PL.UTF-8\n`), category);
        verify(!text.includes("LANG="));
        verify(!text.includes("LC_MESSAGES"));
    }

    function test_no_formats_leave_the_systems_language() {
        compare(Locales.environment("").split("\n").filter(l => l && !l.startsWith("#")), []);
    }

    function test_qt_names_have_no_encoding() {
        compare(Locales.qtName("de_DE.UTF-8"), "de_DE");
    }
}
