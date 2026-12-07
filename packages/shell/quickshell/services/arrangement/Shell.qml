// How the shell is arranged, and which panel is open. Bars sit on the
// screens' edges (ShellBar.qml), each from its record in Settings.bars,
// { edge, style, fill, size, screens }: the system bar, a band with the
// clock and the status buttons, and the dock, floating, with Apps, the
// workspaces, and the quick actions. Items go where their records say
// (bars.js): the shell places its own (its defaults' items) and each
// extension its items (Extension.qml, an item's `place`); Settings.items
// keeps what the person moved, over that. On a bar as deep as the dock,
// buttons can be half size, two to a slot. Settings > Bars changes it
// (ShellEditor.qml), through the functions here.
//
// A button that opens a panel tells where it is on the screen, and the panel
// opens beside it, off the bar (Popout.qml). One panel is open at a time.
pragma Singleton
import QtQuick
import Quickshell
import "bars.js" as Bars
import qs.services

Singleton {
    id: shell

    readonly property list<string> edges: ["Top", "Bottom", "Left", "Right"]
    readonly property list<string> aligns: Bars.aligns
    // The bars, by name, in the order of Settings.bars.
    readonly property list<string> barNames: Object.keys(Settings.bars ?? {})
    // The items, by id, with their names (Extensions.items).
    readonly property var items: {
        const result = {};
        for (const [name, item] of Object.entries(Extensions.items))
            result[name] = item.label ?? name;
        return result;
    }
    // Items that keep their size: widgets. The rest are buttons, which can be
    // half size.
    readonly property list<string> widgets: Object.entries(Extensions.items)
        .filter(([, item]) => item.kind === "widget").map(([name]) => name)
    // Every item's record: where its extension places it, with what the
    // person changed over that (bars.js).
    readonly property var records: {
        const places = {};
        for (const [name, item] of Object.entries(Extensions.items))
            places[name] = item.place ?? {};
        return Bars.records(places, Settings.items);
    }
    // What the hot corner fans out (HotCorner.qml): the items that do
    // something with a tap (Extension.qml's items' `tap`), but the hidden
    // ones, in the order they stand on the bars, the last nearest the corner:
    // [{ name, icon, tap: (screen, rect) => ... }].
    readonly property var corner: {
        const along = [];
        for (const name of barNames)
            for (const align of aligns)
                along.push(...(layout.bars[name]?.[align] ?? []));
        return along.filter(id => Extensions.items[id]?.tap).reverse()
            .map(id => ({ name: id, icon: Extensions.items[id].icon ?? "", tap: Extensions.items[id].tap }));
    }
    // Each bar's items by where they align, and the hidden ones.
    readonly property var layout: Bars.layout(records, Settings.bars ?? {})
    readonly property list<string> hidden: layout.hidden

    // The open panel: the item's that opens it, such as "notifications", or
    // "layout" and "window", or none; the screen it is open on, by name; the
    // place of what opened it on that screen; and the edge and depth of the
    // bar it opens from.
    property string panel
    property string panelScreen
    property rect anchor
    property string edge: "Bottom"
    property real depth
    // The workspace whose layout menu is open, by id.
    property int workspace
    // The item selected in Settings > Bars's layout, by id, whose options
    // Settings lists (optionsOf).
    property string editing

    // Every bar window, for panels to keep open while one is clicked, so its
    // buttons can switch panels.
    property list<QtObject> bars

    // The bar that has the keyboard (Super+B, ShellBar.qml), by its screen
    // and its name, or none; it lends it to a panel it opens, and takes it
    // back when the panel closes. Escape gives it back to the windows.
    property string keyboardScreen
    property string keyboardBar

    // Gives the keyboard to the first bar of a screen shown there, or takes
    // it back from the bars.
    function focusBars(screen: string) {
        if (keyboardScreen === screen) {
            leaveBars();
            return;
        }
        keyboardBar = barNames.find(b => onScreen(bar(b), screen)) ?? "";
        keyboardScreen = keyboardBar ? screen : "";
    }

    // The keyboard goes from a bar to the next one of its screen, or the
    // one before, round.
    function nextBar(by: int) {
        const shown = barNames.filter(b => onScreen(bar(b), keyboardScreen));
        if (shown.length)
            keyboardBar = shown[(shown.indexOf(keyboardBar) + by + shown.length) % shown.length];
    }

    function leaveBars() {
        keyboardScreen = "";
        keyboardBar = "";
    }

    // A bar's record, and of it: its edge, whether it floats, and how far it
    // reaches into the screen, its depth.
    function bar(name: string): var {
        return Settings.bars?.[name] ?? {};
    }

    function edgeOf(name: string): string {
        return bar(name).edge ?? "Top";
    }

    function floats(name: string): bool {
        return bar(name).style === "floating";
    }

    function sizeOf(name: string): int {
        return bar(name).size ?? 30;
    }

    function depthOf(name: string): real {
        // A band stands 5 px past its items on each side; the dock, a gap
        // off the edge.
        return floats(name) ? sizeOf(name) + Theme.gap : sizeOf(name) + 10;
    }

    // How far the bars on an edge reach into the screen together.
    function depthAt(edge: string): real {
        return barNames.filter(b => edgeOf(b) === edge).reduce((sum, b) => sum + depthOf(b), 0);
    }

    // The first bar on an edge, or "".
    function barAt(edge: string): string {
        return barNames.find(b => edgeOf(b) === edge) ?? "";
    }

    // Changes a bar's record: { key: value }.
    function setBar(name: string, change: var) {
        const next = JSON.parse(JSON.stringify(Settings.bars));
        next[name] = Object.assign(next[name] ?? {}, change);
        Settings.bars = next;
    }

    // Moves a bar to an edge; a bar there takes its place.
    function place(name: string, edge: string) {
        const from = edgeOf(name);
        const other = barNames.find(b => b !== name && edgeOf(b) === edge);
        const next = JSON.parse(JSON.stringify(Settings.bars));
        if (other)
            next[other].edge = from;
        next[name].edge = edge;
        Settings.bars = next;
    }

    // Moves an item to a bar, aligned at its start, center, or end, at an
    // index of the items shown there, or last for -1; with no bar, off the
    // bars, among the hidden items. A required item, such as the system
    // menu, the way to Settings, always stays on a bar.
    function move(item: string, bar: string, align: string, index: int) {
        if (!bar && !canHide(item))
            return;
        save(Bars.move(records, Settings.bars, item, bar, align, index));
    }

    // Moves an item one place earlier (-1) or later (1) on its bar, past the
    // edge of the items aligned with it to the next ones.
    function step(item: string, delta: int) {
        const change = Bars.step(records, Settings.bars, item, delta);
        if (change)
            save(change);
    }

    // Puts a hidden item back where it was, last there.
    function show(item: string) {
        save(Bars.show(records, Settings.bars, item));
    }

    // Keeps the records a move changes.
    function save(change: var) {
        const next = JSON.parse(JSON.stringify(Settings.items ?? {}));
        for (const id of Object.keys(change))
            next[id] = Object.assign(next[id] ?? {}, change[id]);
        Settings.items = next;
    }

    // Where an item is: { bar, align, index }, bar "" when hidden.
    function find(item: string): var {
        return Bars.find(layout, item);
    }

    function canHide(item: string): bool {
        return !(Extensions.items[item]?.required ?? false);
    }

    function canHalve(item: string): bool {
        return !widgets.includes(item);
    }

    // Whether a bar has room for two half-size buttons across it.
    function halves(name: string): bool {
        return sizeOf(name) >= 56;
    }

    // Whether an item is half size: set so, a button, and on a bar with room.
    function isHalf(item: string): bool {
        const at = find(item);
        return records[item]?.size === "half" && canHalve(item) && !!at?.bar && halves(at.bar);
    }

    function setHalf(item: string, half: bool) {
        save({ [item]: { size: half ? "half" : "full" } });
    }

    // The primary screen, by name: the displays' (what provides "displays"),
    // or else the first.
    readonly property string primaryScreen: Extensions.provided("displays")?.primary || (Quickshell.screens[0]?.name ?? "")

    // Whether a bar's or an item's record, by its `screens`, shows on a
    // screen: on all, or only on the primary one.
    function onScreen(record: var, screen: string): bool {
        return (record?.screens ?? "all") !== "primary" || screen === primaryScreen;
    }

    // Whether an item shows on a bar of a screen, as its record says: on that
    // screen, and always or, for one needed only now and then, while it is.
    function shows(item: string, screen: string): bool {
        const entry = Extensions.items[item];
        return !!entry && onScreen(records[item], screen)
            && (records[item]?.show === "always" || (entry.needed ?? true));
    }

    // The options of an item that Settings > Bars lists when it is
    // selected (editing), as Settings' rows: those every item has,
    // whether it always shows and on which screens, then its own
    // (Extension.qml's options).
    function optionsOf(item: string): var {
        const entry = Extensions.items[item];
        const record = records[item];
        if (!entry || !record)
            return [];
        const rows = [];
        if (entry.needed !== undefined)
            rows.push({ label: qsTr("Shows"), detail: qsTr("Always, or only while it has something to show"), kind: "choice",
                options: choices(["Always", "When needed"]), selected: record.show === "always" ? "Always" : "When needed",
                select: o => save({ [item]: { show: o === "Always" ? "always" : "needed" } }) });
        if (Quickshell.screens.length > 1)
            rows.push({ label: qsTr("Screens"), detail: qsTr("On every screen, or only on the primary one"), kind: "choice",
                options: choices(["All screens", "Primary screen"]), selected: record.screens === "primary" ? "Primary screen" : "All screens",
                select: o => save({ [item]: { screens: o === "Primary screen" ? "primary" : "all" } }) });
        return rows.concat(entry.options ?? []);
    }

    // A bar's sizes to choose from, by its style, in pixels across.
    // The words the options of bars and items show, in the person's
    // language, by the value they stand for.
    readonly property var words: ({
        Top: qsTr("Top"), Bottom: qsTr("Bottom"), Left: qsTr("Left"), Right: qsTr("Right"),
        Small: qsTr("Small"), Normal: qsTr("Normal"), Large: qsTr("Large"),
        None: qsTr("None"), Glass: qsTr("Glass"), Solid: qsTr("Solid"),
        Wallpaper: qsTr("Wallpaper"), Theme: qsTr("Theme"), Light: qsTr("Light"), Dark: qsTr("Dark"),
        Always: qsTr("Always"), "When needed": qsTr("When needed"),
        "All screens": qsTr("All screens"), "Primary screen": qsTr("Primary screen"),
        // The bars' names, as the shell's defaults give them.
        "System bar": qsTr("System bar"), Dock: qsTr("Dock"),
    })
    // A bar's name, as shown.
    function barLabel(name: string): string {
        const label = bar(name).label ?? name;
        return words[label] ?? label;
    }
    // Options of a choice, each [the word shown, the value].
    function choices(values: var): var {
        return values.map(v => [words[v] ?? v, v]);
    }

    function sizesOf(name: string): var {
        return floats(name) ? { Small: 48, Normal: 60, Large: 72 } : { Small: 26, Normal: 30, Large: 36 };
    }

    // A bar's options in Settings > Bars, as Settings' rows: its edge, its
    // size, on which screens, and a band's fill.
    // A bar's colors in Settings > Bars, after its options: its text, icons,
    // and glass light or dark by the wallpaper behind it, with the theme, or
    // always light or dark, in the light or the dark theme's colors.
    function colorsRow(name: string): var {
        return { label: qsTr("%1 colors").arg(barLabel(name)), detail: qsTr("Light or dark by the wallpaper behind it, with the theme, or always"), kind: "choice",
                 options: choices(["Wallpaper", "Theme", "Light", "Dark"]), selected: bar(name).colors ?? "Wallpaper",
                 select: o => setBar(name, { colors: o }),
                 changed: (bar(name).colors ?? "Wallpaper") !== "Wallpaper", reset: () => setBar(name, { colors: "Wallpaper" }) };
    }

    function barRows(name: string): var {
        const label = barLabel(name);
        const sizes = sizesOf(name);
        const size = Object.keys(sizes).find(k => sizes[k] === sizeOf(name)) ?? "Normal";
        return [
            { label: label, detail: qsTr("The edge of the screen it stands on"), kind: "choice",
              options: choices(edges), selected: edgeOf(name), select: o => place(name, o) },
            { label: qsTr("%1 size").arg(label), detail: qsTr("How large its items are"), kind: "choice",
              options: choices(Object.keys(sizes)), selected: size, select: o => setBar(name, { size: sizes[o] }) },
            ...(Quickshell.screens.length > 1 ? [{ label: qsTr("%1 screens").arg(label), detail: qsTr("On every screen, or only on the primary one"),
              kind: "choice", options: choices(["All screens", "Primary screen"]),
              selected: bar(name).screens === "primary" ? "Primary screen" : "All screens",
              select: o => setBar(name, { screens: o === "Primary screen" ? "primary" : "all" }) }] : []),
            ...(floats(name) ? [] : [{ label: qsTr("%1 background").arg(label), detail: qsTr("Fill behind its items"), kind: "choice",
              options: choices(["None", "Glass", "Solid"]), selected: bar(name).fill ?? "None",
              select: o => setBar(name, { fill: o }) }]),
        ];
    }

    // A bar's items aligned at its start, center, or end, in slots across the
    // bar; half-size ones pair up where it has room.
    function slots(bar: string, align: string): var {
        return Bars.slots(layout.bars[bar]?.[align] ?? [], records, halves(bar), widgets);
    }

    function toggle(name: string, screen: string, anchor: rect, edge: string, depth: real) {
        if (panel === name && panelScreen === screen) {
            close();
            return;
        }
        shell.anchor = anchor;
        shell.edge = edge;
        shell.depth = depth;
        panelScreen = screen;
        panel = name;
    }

    // A keyboard shortcut asks for a panel on a screen (Shortcuts.qml); the
    // item that opens it on that screen's bars opens it (ShellItem.qml).
    signal requested(name: string, screen: string)

    // Opens a panel as its item would, or closes it. With the item off the
    // bars, the panel opens from the middle of the system bar.
    function request(name: string, screen: string) {
        if (isOpen(name, screen)) {
            close();
            return;
        }
        requested(name, screen);
        const target = Quickshell.screens.find(s => s.name === screen);
        if (isOpen(name, screen) || !target)
            return;
        const edge = edgeOf(barNames[0] ?? "");
        const across = edge === "Top" || edge === "Bottom";
        toggle(name, screen, Qt.rect(across ? target.width / 2 : edge === "Left" ? 0 : target.width,
            across ? (edge === "Top" ? 0 : target.height) : target.height / 2, 0, 0), edge, Theme.barHeight);
    }

    function isOpen(name: string, screen: string): bool {
        return panel === name && panelScreen === screen;
    }

    function close() {
        panel = "";
    }
}
