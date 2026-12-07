// The people who use the computer (users.js), run by qmltestrunner.
import QtQuick
import QtTest
import "users.js" as Users

TestCase {
    name: "Users"

    function test_records_are_read_by_name_with_whether_they_administer() {
        const text = '{"userName":"zoe","realName":"Zoë","memberOf":["wheel"],"service":"io.systemd.Home"}\n'
            + '{"userName":"adam","memberOf":[],"service":"io.systemd.Home"}\n';
        compare(Users.parse(text), [
            { user: "adam", name: "adam", groups: [], admin: false, homed: true },
            { user: "zoe", name: "Zoë", groups: ["wheel"], admin: true, homed: true },
        ]);
        compare(Users.parse('[{"userName":"a"}]').length, 1);
        compare(Users.parse("nonsense"), []);
    }

    function test_an_administrator_is_in_wheel_and_keeps_the_other_groups() {
        compare(Users.groupsFor(["audio"], true), ["audio", "wheel"]);
        compare(Users.groupsFor(["audio", "wheel"], false), ["audio"]);
    }

    function test_a_user_name_comes_from_the_first_name() {
        compare(Users.userName("Zoë Kowalska", []), "zoe");
        compare(Users.userName("Łukasz", []), "lukasz");
        compare(Users.userName("Anna", ["anna"]), "anna2");
        compare(Users.userName("123", []), "");
    }
}
