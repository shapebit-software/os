// Settings as defaults and changes (store.js), run with qmltestrunner.
import QtQuick
import QtTest
import "store.js" as Store

TestCase {
    name: "Store"

    QtObject {
        id: adapter

        property string accent: "Violet"
        property list<string> keyboards: ["us"]
        property var scales: ({ "eDP-1": 1.25 })
        signal updated
    }

    function test_changes_go_over_the_defaults() {
        const merged = Store.merge({ accent: "Violet", gaps: "Normal" }, { accent: "Blue" });
        compare(merged, { accent: "Blue", gaps: "Normal" });
    }

    function test_objects_merge_by_key_and_arrays_are_replaced() {
        const merged = Store.merge({ scales: { a: 1, b: 2 }, keyboards: ["us", "pl"] },
            { scales: { b: 3 }, keyboards: ["de"] });
        compare(merged, { scales: { a: 1, b: 3 }, keyboards: ["de"] });
    }

    function test_null_takes_a_default_away() {
        compare(Store.merge({ scales: { a: 1, b: 2 } }, { scales: { a: null } }), { scales: { b: 2 } });
    }

    function test_only_what_differs_is_kept() {
        const defaults = { accent: "Violet", gaps: "Normal", scales: { a: 1 } };
        compare(Store.diff({ accent: "Blue", gaps: "Normal", scales: { a: 1 } }, defaults), { accent: "Blue" });
        compare(Store.diff(Store.merge(defaults, {}), defaults), {});
    }

    function test_a_key_taken_from_a_default_object_is_null() {
        const defaults = { scales: { a: 1, b: 2 } };
        const changes = Store.diff({ scales: { b: 2 } }, defaults);
        compare(changes, { scales: { a: null } });
        compare(Store.merge(defaults, changes), { scales: { b: 2 } });
    }

    function test_what_differs_comes_back_the_same() {
        const defaults = { accent: "Violet", scales: {}, keyboards: [] };
        const value = { accent: "Blue", scales: { a: 1.25 }, keyboards: ["us"] };
        compare(Store.merge(defaults, Store.diff(value, defaults)), value);
    }

    function test_a_snapshot_holds_the_properties_as_plain_values() {
        compare(Store.snapshot(adapter), { accent: "Violet", keyboards: ["us"], scales: { "eDP-1": 1.25 } });
    }

    function test_a_file_that_is_not_an_object_is_empty() {
        compare(Store.parse(""), {});
        compare(Store.parse("[1]"), {});
        compare(Store.parse("{\"a\": 1}"), { a: 1 });
    }

    function test_a_name_is_one_files() {
        verify(Store.claim("demo"));
        verify(!Store.claim("demo"));
        Store.release("demo");
        verify(Store.claim("demo"));
        Store.release("demo");
    }

    function test_without_drops_the_keys_named() {
        compare(Store.without({ a: 1, b: 2 }, ["a"]), { b: 2 });
    }
}
