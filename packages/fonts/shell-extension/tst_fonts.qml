// The person's fonts as fontconfig rules (fonts.js), run by qmltestrunner.
import QtQuick
import QtTest
import "fonts.js" as Fonts

TestCase {
    name: "Fonts"

    function test_only_the_roles_chosen_have_a_rule() {
        const text = Fonts.rules({ ui: "", sansSerif: "", serif: "Noto Serif", monospace: "" });
        compare(text.match(/<alias /g).length, 1);
        verify(text.includes("<family>serif</family>\n    <prefer><family>Noto Serif</family></prefer>"));
    }

    function test_the_rules_are_strong_as_the_systems() {
        verify(Fonts.rules({ ui: "Inter" }).includes('<alias binding="same">\n    <family>system-ui</family>'));
    }

    function test_none_chosen_is_a_file_without_rules() {
        verify(!Fonts.rules({}).includes("<alias"));
        verify(Fonts.rules({}).includes("<fontconfig>\n</fontconfig>"));
    }

    function test_names_are_escaped() {
        verify(Fonts.rules({ monospace: "A&B <Mono>" }).includes("<family>A&amp;B &lt;Mono&gt;</family>"));
    }

    function test_families_are_listed_once_and_sorted() {
        compare(Fonts.families("Noto Sans\nIBM Plex Sans\n\nNoto Sans\n"), ["IBM Plex Sans", "Noto Sans"]);
    }
}
