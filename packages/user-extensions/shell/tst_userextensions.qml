// What the host says of the person's own extensions, as the shell has it
// (userextensions.js), run with qmltestrunner.
import QtQuick
import QtTest
import "userextensions.js" as Logic

TestCase {
    name: "UserExtensions"

    readonly property var states: ({
        "org.example.weather": {
            id: "org.example.weather", name: "Weather",
            items: { now: { id: "now", label: "18°", icon: "weather-clear", panel: "details", place: { bar: "dock" } },
                     alone: { id: "alone", label: "!", panel: "missing" } },
            panels: { details: { id: "details", rows: [{ kind: "value", label: "Wind", value: "12" }] } },
            settings: [{ kind: "toggle", id: "alerts", label: "Alerts", on: true }],
        },
        "org.example.quiet": { id: "org.example.quiet", name: "Quiet", items: {}, panels: {}, settings: [] },
    })

    function test_items_are_keyed_by_extension_and_item_and_placed() {
        const items = Logic.items(states);
        compare(Object.keys(items).sort(), ["org.example.weather/alone", "org.example.weather/now"]);
        compare(items["org.example.weather/now"].panel, "org.example.weather/details");
        compare(items["org.example.weather/now"].place, { bar: "dock", align: "end", order: 65 });
        compare(items["org.example.weather/alone"].panel, "", "a panel that is not there opens nothing");
    }

    function test_a_panel_is_found_by_its_key() {
        const found = Logic.panel(states, "org.example.weather/details");
        compare(found.name, "Weather");
        compare(found.rows.length, 1);
        compare(Logic.panel(states, "org.example.weather/none"), null);
        compare(Logic.panel(states, "notifications"), null);
    }

    function test_rows_say_what_the_person_did() {
        const said = [];
        const rows = Logic.rows([
            { kind: "toggle", id: "alerts", label: "Alerts", on: true },
            { kind: "choice", id: "units", label: "Units", options: ["C", "F"], selected: "C" },
            { kind: "slider", id: "volume", label: "Volume", value: 0.5 },
            { kind: "button", id: "refresh", label: "Refresh", action: "Go" },
            { kind: "list", id: "cities", label: "Cities", entries: [{ id: "waw", label: "Warsaw" }] },
        ], event => said.push(event), { list: "a list's control" });
        rows[0].toggle();
        rows[1].select("F");
        rows[2].move(0.25);
        rows[3].run();
        rows[4].pick("waw");
        compare(said, [{ row: "alerts", value: false }, { row: "units", value: "F" }, { row: "volume", value: 0.25 },
                       { row: "refresh" }, { row: "cities", entry: "waw" }]);
        compare(rows[4].kind, "wide");
        compare(rows[4].control, "a list's control");
    }

    function test_each_extension_with_settings_has_a_section() {
        const sections = Logic.sections(states, () => {}, null);
        compare(sections.length, 1);
        compare(sections[0].id, "user:org.example.weather");
        compare(sections[0].group, "extensions");
    }

    function test_what_an_extension_asks_for_says_itself_before_it_is_on() {
        const set = [];
        const rows = Logic.catalogRows([
            { id: "a.b", name: "A", state: "off", permissions: ["network", "files:Music:rw"] },
            { id: "c.d", name: "C", state: "asks", permissions: ["window"] },
            { id: "e.f", name: "E", state: "on", permissions: [] },
            { id: "broken", name: "broken", state: "broken" },
        ], (id, on, permissions) => set.push([id, on, permissions]));
        compare(rows[0].detail, "Asks for the network, your Music folder, to change it");
        compare(rows[1].detail, "Asks for more: a window of its own. Turn it on to allow.");
        compare(rows[1].on, false);
        compare(rows[2].on, true);
        compare(rows[3].kind, "info");
        rows[0].toggle();
        rows[2].toggle();
        compare(set, [["a.b", true, ["network", "files:Music:rw"]], ["e.f", false, []]]);
    }
}
