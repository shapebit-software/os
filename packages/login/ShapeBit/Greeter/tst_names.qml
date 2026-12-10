// A person's initials (names.js), run with qmltestrunner.
import QtQuick
import QtTest
import "names.js" as Names

TestCase {
    name: "Names"

    function test_the_first_letters_of_the_first_two_words() {
        compare(Names.initials("Alex Rivera"), "AR");
        compare(Names.initials("ada lovelace byron"), "AL");
    }

    function test_one_word_gives_one_letter() {
        compare(Names.initials("alex"), "A");
    }

    function test_spaces_around_the_words_count_for_nothing() {
        compare(Names.initials("  Alex   Rivera "), "AR");
        compare(Names.initials(""), "");
    }
}
