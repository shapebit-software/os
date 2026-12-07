// What extensions add to the shell, merged into its own
// (packages/shell/quickshell/services/arrangement/extensions.js), run with qmltestrunner by the
// testkit's plugin.
import QtQuick
import QtTest
import "extensions.js" as Merge

TestCase {
    name: "Extensions"

    readonly property var own: [{ id: "account", rows: [] }, { id: "network", rows: [] }, { id: "apps", rows: [] }]
    readonly property var ownGroups: ({ personal: ["account"], devices: ["network"], system: ["apps"] })
    readonly property var page: Component { Item {} }
    readonly property var assistant: ({
        name: "assistant",
        sections: [{ id: "assistant", rows: [], group: "personal", after: "account" }],
        pages: {
            "assistant-models": { title: "Models", section: "assistant", component: page },
            "assistant-permissions": { title: "Permissions", section: "assistant", rows: [{ label: "Web" }] },
        },
        shortcuts: { "super-up": () => "assistant" },
        items: { assistant: { icon: "M1 1", component: page, tap: () => {} } },
        provides: { tidy: text => `tidied ${text}` },
    })
    readonly property var capture: ({
        name: "capture",
        sections: [{ id: "capture", rows: [] }],
        shortcuts: { "screenshot": () => "capture", "super-up": () => "capture" },
        rows: { network: [{ label: "Capture" }], "assistant-permissions": [{ label: "Screen" }] },
    })
    readonly property var dictation: ({
        rows: { network: [{ label: "Dictation" }], nowhere: [{ label: "Lost" }] },
    })

    function test_without_extensions_the_shell_is_its_own() {
        compare(Merge.sections(own, []), own);
        compare(Merge.groups(ownGroups, []), [["account"], ["network"], ["apps"]]);
        compare(Merge.pages({ wifi: ["Wi-Fi", "network"] }, []), { wifi: ["Wi-Fi", "network"] });
        compare(Merge.pageComponents([]), []);
        compare(Merge.shortcuts([]), {});
    }

    function test_a_extensions_sections_follow_the_shells() {
        compare(Merge.sections(own, [assistant, capture]).map(s => s.id), ["account", "network", "apps", "assistant", "capture"]);
    }

    function test_a_section_goes_after_the_one_it_names_or_last_of_the_last_group() {
        compare(Merge.groups(ownGroups, [assistant, capture]), [["account", "assistant"], ["network"], ["apps", "capture"]]);
    }

    function test_a_section_goes_before_the_one_it_names() {
        const store = { sections: [{ id: "store", group: "system", before: "apps" }] };
        compare(Merge.groups(ownGroups, [capture, store]), [["account"], ["network"], ["store", "apps", "capture"]]);
    }

    function test_the_shells_groups_are_not_changed() {
        Merge.groups(ownGroups, [assistant]);
        compare(ownGroups.personal, ["account"]);
    }

    function test_pages_are_titled_and_rows_or_their_own() {
        compare(Merge.pages({}, [assistant]), {
            "assistant-models": ["Models", "assistant"],
            "assistant-permissions": ["Permissions", "assistant"],
        });
        compare(Merge.pageRows({}, [assistant]), { "assistant-permissions": [{ label: "Web" }] });
        const own = Merge.pageComponents([assistant]);
        compare(own.length, 1);
        compare(own[0].id, "assistant-models");
        verify(own[0].component === page);
    }

    function test_what_loads_is_what_the_shell_needs_and_what_is_on() {
        const essential = ["lock", "account"];
        verify(Merge.loads("clock", essential, [], false));
        verify(!Merge.loads("clock", essential, ["clock"], false));
        verify(!Merge.loads("clock", essential, [], true));
        verify(Merge.loads("lock", essential, ["lock"], true));
    }

    function test_what_an_extension_throws_stays_in_it() {
        const said = [];
        const report = problem => said.push(problem);
        const broken = { name: "broken", items: { b: { tap: () => { throw new Error("tap"); } } },
                         shortcuts: { s: () => { throw new Error("key"); }, locked: { whileLocked: true, run: () => 7 } },
                         provides: { p: () => { throw new Error("give"); }, value: 3 } };
        compare(Merge.items([broken], report).b.tap(), undefined);
        compare(Merge.shortcuts([broken], report).s.run("eDP-1"), undefined);
        compare(Merge.shortcuts([broken], report).locked.run(), 7);
        compare(Merge.shortcuts([broken], report).locked.whileLocked, true);
        compare(Merge.provided([broken], "p", report)(), undefined);
        compare(Merge.provided([broken], "value", report), 3);
        compare(said, ['broken: item "b": Error: tap', 'broken: shortcut "s": Error: key', 'broken: provided "p": Error: give']);
    }

    function test_a_later_extensions_shortcut_takes_the_name() {
        const shortcuts = Merge.shortcuts([assistant, capture]);
        compare(Object.keys(shortcuts).sort(), ["screenshot", "super-up"]);
        compare(shortcuts["super-up"].run(), "capture");
    }

    function test_items_are_every_extensions() {
        compare(Object.keys(Merge.items([assistant, capture])), ["assistant"]);
        compare(Merge.items([]), {});
    }

    function test_a_extension_does_for_others_what_it_provides() {
        compare(Merge.provided([capture, assistant], "tidy")("words"), "tidied words");
        compare(Merge.provided([capture], "tidy"), null);
    }

    function test_extensions_add_rows_to_others_sections_and_pages_after_theirs() {
        const own = [{ id: "account", rows: [] }, { id: "network", rows: [{ label: "Wi-Fi" }] }];
        const sections = Merge.sections(own, [capture, dictation]);
        compare(sections[1].rows.map(r => r.label), ["Wi-Fi", "Capture", "Dictation"]);
        compare(own[1].rows.length, 1);
        compare(Merge.pageRows({}, [assistant, capture])["assistant-permissions"].map(r => r.label), ["Web", "Screen"]);
        compare(Object.keys(Merge.pageRows({}, [dictation])), []);
    }

    function test_portals_are_every_extensions() {
        const handler = { ask: () => {} };
        compare(Merge.portals([assistant, { portals: { screenshot: handler } }]), { screenshot: handler });
        compare(Merge.portals([]), {});
    }

    readonly property var ownNames: ({ sections: ["account", "network", "apps"], groups: ["personal", "devices", "system"], pages: ["wifi"],
                                       items: ["clock"], bars: ["system", "dock"] })

    function test_extensions_that_keep_to_extension_qml_have_no_problems() {
        compare(Merge.problems(ownNames, [assistant, { name: "dictation", rows: {} }]), []);
    }

    function test_a_misspelled_key_is_a_problem() {
        const typo = { name: "typo", sections: [{ id: "typo", befor: "apps" }], items: { typo: { icn: "M1 1", tapp: () => {} } },
                       pages: { "typo-page": { titel: "Typo" } } };
        compare(Merge.problems(ownNames, [typo]), [
            'typo: section "typo" has no key "befor"',
            'typo: page "typo-page" has no key "titel"',
            'typo: item "typo" has no key "icn"',
            'typo: item "typo" has no key "tapp"',
        ]);
    }

    function test_what_the_shell_needs_and_nothing_provides_is_a_problem() {
        const needs = Object.assign({ required: ["tidy", "lock"] }, ownNames);
        compare(Merge.problems(needs, [assistant]), ['nothing provides "lock"']);
    }

    function test_an_item_placed_where_there_is_no_bar_is_a_problem() {
        const placed = { name: "placed", items: {
            good: { place: { bar: "dock", align: "end", order: 10, size: "half" } },
            lost: { place: { bar: "side" } },
            askew: { place: { align: "middle" } },
            wide: { kind: "widget", place: { size: "half" } },
            clock: {},
        } };
        compare(Merge.problems(ownNames, [placed]), [
            'placed: item "lost" is placed on no bar "side"',
            'placed: item "askew" aligns at no "middle"',
            'placed: item "wide" is a widget, which cannot be half size',
            'placed: item "clock" is the shell\'s too',
        ]);
    }

    function test_a_group_that_is_not_there_is_a_problem() {
        const lost = { name: "lost", sections: [{ id: "lost", group: 2 }] };
        compare(Merge.problems(ownNames, [lost]), ['lost: section "lost" names no group "2"']);
        compare(Merge.groups(ownGroups, [lost]), [["account"], ["network"], ["apps", "lost"]]);
    }

    function test_a_name_that_two_take_is_a_problem() {
        const again = { name: "again", sections: [{ id: "network" }], pages: { wifi: { title: "Wi-Fi" } },
                        items: { assistant: {} }, provides: { tidy: () => {} } };
        compare(Merge.problems(ownNames, [assistant, capture]), ['capture: shortcut "super-up" is assistant\'s too']);
        compare(Merge.problems(ownNames, [assistant, capture, again]), [
            'capture: shortcut "super-up" is assistant\'s too',
            'again: section "network" is the shell\'s too',
            'again: page "wifi" is the shell\'s too',
            'again: item "assistant" is assistant\'s too',
            'again: provided "tidy" is assistant\'s too',
        ]);
    }

    function test_activity_is_every_extensions_in_their_order() {
        const shot = { activity: [{ kind: "recording", elapsed: "0:01" }] };
        const voice = { activity: [{ kind: "voice", level: 0.5 }] };
        compare(Merge.activity([shot, assistant, voice]).map(a => a.kind), ["recording", "voice"]);
        compare(Merge.activity([]), []);
    }

    function test_welcome_steps_go_by_their_order_among_the_shells() {
        const own = [{ id: "network", order: 0 }, { id: "extras", order: 30 }];
        const apps = { name: "apps", welcome: [{ id: "apps", order: 20 }, { id: "browser", order: 10 }] };
        const late = { name: "late", welcome: [{ id: "late" }] };
        compare(Merge.welcome(own, [late, apps]).map(s => s.id), ["network", "browser", "apps", "extras", "late"]);
        compare(Merge.welcome(own, []).map(s => s.id), ["network", "extras"]);
    }

    function test_a_welcome_step_the_shell_has_is_a_problem() {
        const again = { name: "again", welcome: [{ id: "network", titel: "Network" }] };
        compare(Merge.problems({ steps: ["network"] }, [again]), [
            'again: step "network" is the shell\'s too',
            'again: step "network" has no key "titel"',
        ]);
    }
}
