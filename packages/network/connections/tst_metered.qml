// Which saved networks are metered (metered.js), run by qmltestrunner.
import QtQuick
import QtTest
import "metered.js" as Metered

TestCase {
    name: "Metered"

    function test_each_saved_network_is_metered_only_if_set() {
        const text = "a1\tno\tHome\nb2\tyes\tPhone\nc3\tunknown\tCafe\\:Guest\n\n";
        compare(Metered.parse(text), {
            "Home": { uuid: "a1", metered: false },
            "Phone": { uuid: "b2", metered: true },
            "Cafe:Guest": { uuid: "c3", metered: false },
        });
    }
}
