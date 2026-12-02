// The bars' layout as data, for Shell.qml, and the unit test tst_bars.qml,
// beside it. Each item has a record, { bar, align, order, hidden, size,
// show, screens }: the bar it is on, by name; where on it, "start",
// "center", or "end"; its place there, lower first, then by id; whether it
// is off the bars, keeping where it goes back to; "full" or "half" size;
// whether it shows "always" or only when "needed", for an item that is not
// always; and on "all" screens or the "primary" one. Each bar has a record
// too, { edge, style, fill, colors, size, screens } (Shell.qml); colors is
// "Wallpaper", "Theme", "Light", or "Dark". A move returns the
// records it changes, as { id: { key: value } }, and changes none it is
// given.
.pragma library

var aligns = ["start", "center", "end"];

// An item's record with every key, from what is set of it.
function record(value) {
    var r = value || {};
    return {
        bar: r.bar || "",
        align: aligns.indexOf(r.align) >= 0 ? r.align : "end",
        order: typeof r.order === "number" ? r.order : 1000,
        hidden: r.hidden === true,
        size: r.size === "half" ? "half" : "full",
        show: r.show === "always" ? "always" : "needed",
        screens: r.screens === "primary" ? "primary" : "all",
    };
}

// The items' records: where each one's extension or the shell places it
// (`places`, { id: record }), with what is saved of it over that
// (`saved`); only items in `places` count, so a saved item that is no more
// is left out.
function records(places, saved) {
    var result = {};
    Object.keys(places).forEach(function (id) {
        result[id] = record(Object.assign({}, places[id], (saved || {})[id] || {}));
    });
    return result;
}

function byOrder(records) {
    return function (a, b) {
        return records[a].order - records[b].order || (a < b ? -1 : a > b ? 1 : 0);
    };
}

// Each bar's items by where they align, in order, and the hidden ones:
// { bars: { bar: { start, center, end } }, hidden }. An item on a bar that
// is not there is hidden.
function layout(records, bars) {
    var result = { bars: {}, hidden: [] };
    Object.keys(bars).forEach(function (bar) {
        result.bars[bar] = { start: [], center: [], end: [] };
    });
    Object.keys(records).sort(byOrder(records)).forEach(function (id) {
        var r = records[id];
        if (r.hidden || !result.bars[r.bar])
            result.hidden.push(id);
        else
            result.bars[r.bar][r.align].push(id);
    });
    return result;
}

// Where an item is: { bar, align, index }, with bar and align "" when
// hidden; null when there is no such item.
function find(layout, id) {
    for (var bar in layout.bars)
        for (var align in layout.bars[bar]) {
            var index = layout.bars[bar][align].indexOf(id);
            if (index >= 0)
                return { bar: bar, align: align, index: index };
        }
    var at = layout.hidden.indexOf(id);
    return at >= 0 ? { bar: "", align: "", index: at } : null;
}

// Moves an item to a bar, aligned, at an index of those items as they are
// shown, with the item still where it was; an index past the end, or below
// 0, puts it last. Those items are numbered again, by tens. With no bar, the
// item is hidden, keeping where it was.
function move(records, bars, id, bar, align, index) {
    var change = {};
    if (!bar) {
        change[id] = { hidden: true };
        return change;
    }
    var lay = layout(records, bars);
    var from = find(lay, id);
    var list = lay.bars[bar][align].filter(function (i) { return i !== id; });
    var at = index < 0 ? list.length : index;
    if (from && from.bar === bar && from.align === align && from.index < at)
        at -= 1;
    list.splice(Math.min(at, list.length), 0, id);
    list.forEach(function (i, n) {
        change[i] = { order: (n + 1) * 10 };
    });
    change[id] = { bar: bar, align: align, order: change[id].order, hidden: false };
    return change;
}

// Moves an item one place toward the start (-1) or the end (1) of its bar:
// among its items, or past their edge to the next alignment of the bar.
// Null when it is at the bar's end already, or hidden.
function step(records, bars, id, delta) {
    var lay = layout(records, bars);
    var from = find(lay, id);
    if (!from || !from.bar)
        return null;
    var list = lay.bars[from.bar][from.align];
    var index = from.index + delta;
    if (index >= 0 && index < list.length)
        return move(records, bars, id, from.bar, from.align, delta > 0 ? index + 1 : index);
    var align = aligns[aligns.indexOf(from.align) + delta];
    if (!align)
        return null;
    return move(records, bars, id, from.bar, align, delta > 0 ? 0 : -1);
}

// Shows a hidden item where it was, last there; on the first bar if its own
// is not there.
function show(records, bars, id) {
    var r = records[id];
    var bar = bars[r.bar] ? r.bar : Object.keys(bars)[0];
    return move(records, bars, id, bar, bars[r.bar] ? r.align : "end", -1);
}

// Items in slots across a bar: half-size ones stand two to a slot, each
// beside the half-size one before it, where the bar has room for halves and
// the item is a button (`whole`, the ids that keep their size).
function slots(ids, records, halves, whole) {
    var out = [];
    var small = function (id) {
        return halves && records[id] && records[id].size === "half" && whole.indexOf(id) < 0;
    };
    ids.forEach(function (id) {
        var last = out[out.length - 1];
        if (small(id) && last && last.length === 1 && small(last[0]))
            last.push(id);
        else
            out.push([id]);
    });
    return out;
}

// The earlier shape's settings by default, which a file of that shape holds
// in full: what equals them is no change, so items follow where their
// extensions place them.
var earlier = {
    systemBar: "Top",
    dock: "Bottom",
    barBackground: "None",
    hiddenItems: [],
    halfItems: ["capture", "dictation"],
    zones: {
        system: { start: ["clock", "notifications"], center: ["tray"],
            end: ["microphone", "sound", "brightness", "network", "language", "battery", "account"] },
        dock: { start: ["apps", "workspaces"], center: [], end: ["capture", "dictation", "assistant"] },
    },
};

// Whether two of the earlier shape's values are the same, the zones' bars
// and alignments in any order.
function sameAsEarlier(key, value) {
    if (key !== "zones")
        return JSON.stringify(value) === JSON.stringify(earlier[key]);
    var bars = {};
    Object.keys(value || {}).concat(Object.keys(earlier.zones)).forEach(function (bar) { bars[bar] = true; });
    return Object.keys(bars).every(function (bar) {
        return aligns.every(function (align) {
            return JSON.stringify(((value || {})[bar] || {})[align] || [])
                === JSON.stringify((earlier.zones[bar] || {})[align] || []);
        });
    });
}

// Saved settings of the shell's earlier shape, { systemBar, dock,
// barBackground, zones, hiddenItems, halfItems }, as bars and records:
// each of them it has that differs from what it was by default, the rest
// left as they are.
function migrate(changes) {
    var next = JSON.parse(JSON.stringify(changes));
    Object.keys(earlier).forEach(function (key) {
        if (next[key] !== undefined && sameAsEarlier(key, next[key]))
            delete next[key];
    });
    var bars = next.bars || {};
    if (next.systemBar !== undefined)
        bars.system = Object.assign(bars.system || {}, { edge: next.systemBar });
    if (next.dock !== undefined)
        bars.dock = Object.assign(bars.dock || {}, { edge: next.dock });
    if (next.barBackground !== undefined)
        bars.system = Object.assign(bars.system || {}, { fill: next.barBackground });
    // One choice for every bar, before each had its own.
    if (next.barColors !== undefined) {
        ["system", "dock"].forEach(function (name) {
            bars[name] = Object.assign(bars[name] || {}, { colors: next.barColors === "Appearance" ? "Theme" : "Wallpaper" });
        });
        delete next.barColors;
    }
    if (Object.keys(bars).length)
        next.bars = bars;
    var items = next.items || {};
    var half = next.halfItems || [];
    var set = function (id, value) {
        items[id] = Object.assign(items[id] || {}, value);
        if (next.halfItems !== undefined)
            items[id].size = half.indexOf(id) >= 0 ? "half" : "full";
    };
    var zones = next.zones || {};
    Object.keys(zones).forEach(function (bar) {
        Object.keys(zones[bar] || {}).forEach(function (align) {
            (zones[bar][align] || []).forEach(function (id, n) {
                set(id, { bar: bar, align: align, order: (n + 1) * 10, hidden: false });
            });
        });
    });
    (next.hiddenItems || []).forEach(function (id) {
        set(id, { hidden: true });
    });
    half.forEach(function (id) {
        if (!items[id])
            set(id, {});
    });
    if (Object.keys(items).length)
        next.items = items;
    ["systemBar", "dock", "barBackground", "zones", "hiddenItems", "halfItems"].forEach(function (key) {
        delete next[key];
    });
    return next;
}
