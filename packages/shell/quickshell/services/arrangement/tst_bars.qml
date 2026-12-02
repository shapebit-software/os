// The bars' layout as data (bars.js), run with qmltestrunner.
import QtQuick
import QtTest
import "bars.js" as Bars

TestCase {
    name: "Bars"

    readonly property var bars: ({ system: { edge: "Top" }, dock: { edge: "Bottom" } })

    function places() {
        return {
            clock: { bar: "system", align: "start", order: 10 },
            sound: { bar: "system", align: "end", order: 10 },
            network: { bar: "system", align: "end", order: 20 },
            account: { bar: "system", align: "end", order: 30 },
            apps: { bar: "dock", align: "start", order: 10 },
            capture: { bar: "dock", align: "end", order: 10, size: "half" },
            dictation: { bar: "dock", align: "end", order: 20, size: "half" },
            assistant: { bar: "dock", align: "end", order: 30 },
        };
    }

    function records(saved) {
        return Bars.records(places(), saved ?? {});
    }

    // The records with a move's changes over them.
    function after(records, change) {
        const next = JSON.parse(JSON.stringify(records));
        for (const id of Object.keys(change))
            next[id] = Object.assign(next[id], change[id]);
        return next;
    }

    function end(records) {
        return Bars.layout(records, bars).bars.system.end;
    }

    function test_items_line_up_by_their_order() {
        const layout = Bars.layout(records(), bars);
        compare(layout.bars.system.end, ["sound", "network", "account"]);
        compare(layout.bars.dock.end, ["capture", "dictation", "assistant"]);
        compare(layout.hidden, []);
    }

    function test_saved_records_go_over_the_places() {
        const r = records({ sound: { order: 40 }, gone: { bar: "dock" } });
        compare(end(r), ["network", "account", "sound"]);
        verify(r.gone === undefined, "an item that is no more is left out");
    }

    function test_move_later_on_the_same_bar() {
        // Dropped before "account", "sound" lands just before it.
        const r = records();
        compare(end(after(r, Bars.move(r, bars, "sound", "system", "end", 2))), ["network", "sound", "account"]);
    }

    function test_move_earlier_on_the_same_bar() {
        const r = records();
        compare(end(after(r, Bars.move(r, bars, "account", "system", "end", 0))), ["account", "sound", "network"]);
    }

    function test_a_move_numbers_the_items_again_by_tens() {
        const r = records();
        const change = Bars.move(r, bars, "account", "system", "end", 0);
        compare(change.account, { bar: "system", align: "end", order: 10, hidden: false });
        compare(change.sound, { order: 20 });
        compare(change.network, { order: 30 });
    }

    function test_move_last_and_to_another_bar() {
        const r = records();
        const layout = Bars.layout(after(r, Bars.move(r, bars, "clock", "dock", "center", -1)), bars);
        compare(layout.bars.system.start, []);
        compare(layout.bars.dock.center, ["clock"]);
    }

    function test_hidden_keeps_its_place_and_shows_there_again() {
        const r = records();
        const hidden = after(r, Bars.move(r, bars, "network", "", "", -1));
        compare(Bars.layout(hidden, bars).hidden, ["network"]);
        compare(end(hidden), ["sound", "account"]);
        compare(hidden.network.bar, "system");
        const shown = after(hidden, Bars.show(hidden, bars, "network"));
        compare(end(shown), ["sound", "account", "network"]);
    }

    function test_an_item_on_a_bar_that_is_not_there_is_hidden() {
        const r = records({ sound: { bar: "side" } });
        compare(Bars.layout(r, bars).hidden, ["sound"]);
        compare(Bars.show(r, bars, "sound").sound.bar, "system");
    }

    function test_a_record_has_every_key_with_its_default() {
        compare(Bars.record({ bar: "dock", align: "middle" }),
            { bar: "dock", align: "end", order: 1000, hidden: false, size: "full", show: "needed", screens: "all" });
        compare(Bars.record({ show: "always", screens: "primary" }).show, "always");
        compare(Bars.record({ show: "always", screens: "primary" }).screens, "primary");
    }

    function test_find_says_where_an_item_is() {
        const layout = Bars.layout(records({ apps: { hidden: true } }), bars);
        compare(Bars.find(layout, "network"), { bar: "system", align: "end", index: 1 });
        compare(Bars.find(layout, "apps"), { bar: "", align: "", index: 0 });
        compare(Bars.find(layout, "nothing"), null);
    }

    function test_step_moves_one_place_and_past_the_edge() {
        const r = records();
        compare(end(after(r, Bars.step(r, bars, "network", 1))), ["sound", "account", "network"]);
        const layout = Bars.layout(after(r, Bars.step(r, bars, "sound", -1)), bars);
        compare(layout.bars.system.center, ["sound"]);
        compare(Bars.step(r, bars, "clock", -1), null);
    }

    function test_half_size_buttons_pair_up_where_the_bar_has_room() {
        const r = records();
        const ids = ["apps", "capture", "dictation", "assistant"];
        compare(Bars.slots(ids, r, true, []), [["apps"], ["capture", "dictation"], ["assistant"]]);
        compare(Bars.slots(ids, r, false, []), [["apps"], ["capture"], ["dictation"], ["assistant"]]);
        compare(Bars.slots(ids, r, true, ["capture"]), [["apps"], ["capture"], ["dictation"], ["assistant"]]);
    }

    function test_the_earlier_shape_becomes_bars_and_records() {
        const migrated = Bars.migrate({
            systemBar: "Left", dock: "Bottom", barBackground: "Glass", accent: "Blue",
            zones: { system: { start: ["clock"], center: [], end: ["sound", "account"] } },
            hiddenItems: ["network"], halfItems: ["capture"],
        });
        compare(migrated.accent, "Blue");
        compare(migrated.bars, { system: { edge: "Left", fill: "Glass" } });
        compare(migrated.items.sound, { bar: "system", align: "end", order: 10, hidden: false, size: "full" });
        compare(migrated.items.account.order, 20);
        compare(migrated.items.network, { hidden: true, size: "full" });
        compare(migrated.items.capture, { size: "half" });
        verify(migrated.zones === undefined && migrated.halfItems === undefined);
    }

    function test_one_choice_of_colors_for_every_bar_becomes_each_bars() {
        const migrated = Bars.migrate({ barColors: "Appearance", bars: { dock: { edge: "Left" } } });
        compare(migrated.bars, { system: { colors: "Theme" }, dock: { edge: "Left", colors: "Theme" } });
        verify(migrated.barColors === undefined);
        compare(Bars.migrate({ barColors: "Wallpaper" }).bars.dock, { colors: "Wallpaper" });
    }

    function test_the_earlier_defaults_are_no_change() {
        const migrated = Bars.migrate({
            systemBar: "Top", dock: "Bottom", barBackground: "None", hiddenItems: [], halfItems: ["capture", "dictation"],
            zones: {
                dock: { center: [], end: ["capture", "dictation", "assistant"], start: ["apps", "workspaces"] },
                system: { center: ["tray"], end: ["microphone", "sound", "brightness", "network", "language", "battery", "account"],
                    start: ["clock", "notifications"] },
            },
            accent: "Blue",
        });
        compare(migrated, { accent: "Blue" });
    }

    function test_only_what_differs_from_the_earlier_defaults_moves() {
        const migrated = Bars.migrate({ systemBar: "Top", dock: "Left", halfItems: ["capture"] });
        compare(migrated.bars, { dock: { edge: "Left" } });
        compare(migrated.items.capture, { size: "half" });
    }

    function test_settings_of_the_new_shape_stay_as_they_are() {
        const settings = { bars: { dock: { edge: "Left" } }, items: { sound: { order: 5 } } };
        compare(Bars.migrate(settings), settings);
    }
}
