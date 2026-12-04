// What the host says of the person's own extensions, as the shell has it
// (UserExtensions.qml), and the unit test tst_userextensions.qml, beside
// it: their items, their rows as Settings' (SettingsRow.qml), their
// sections, and the rows that turn them on and off. Each function returns new
// values and changes none it is given.
.pragma library

// Where an item goes until the person moves it, when its extension does
// not say: the end of the system bar, after the shell's own.
var place = { bar: "system", align: "end", order: 65 };

// The items of every extension, by "ID/ITEM": { id, extension, item,
// label, icon, tooltip, badge, panel ("ID/PANEL" or ""), place }.
function items(states) {
    var result = {};
    Object.keys(states).forEach(function (id) {
        var state = states[id];
        Object.keys(state.items || {}).forEach(function (key) {
            var item = state.items[key];
            result[id + "/" + key] = {
                id: id + "/" + key,
                extension: id,
                name: state.name,
                item: key,
                label: item.label || "",
                icon: item.icon || "",
                tooltip: item.tooltip || "",
                badge: item.badge || "",
                panel: item.panel && state.panels && state.panels[item.panel] ? id + "/" + item.panel : "",
                place: Object.assign({}, place, item.place || {}),
            };
        });
    });
    return result;
}

// A panel by "ID/PANEL": { extension, panel, name, rows }, or null.
function panel(states, key) {
    var at = key.indexOf("/");
    if (at < 0)
        return null;
    var id = key.slice(0, at);
    var state = states[id];
    var found = state && state.panels ? state.panels[key.slice(at + 1)] : null;
    return found ? { extension: id, panel: found.id, name: state.name, rows: found.rows } : null;
}

// An extension's rows as Settings' rows, whose controls say what the person
// did: send(event), an event as the protocol has it. Progress, a picture,
// and a list are wide rows, drawn by `controls` { progress, image, list }.
function rows(list, send, controls) {
    return (list || []).map(function (row) {
        var out = { label: row.label, detail: row.detail, kind: row.kind };
        switch (row.kind) {
        case "value":
            out.value = row.value;
            break;
        case "toggle":
            out.on = row.on;
            out.toggle = function () { send({ row: row.id, value: !row.on }); };
            break;
        case "choice":
            out.options = row.options;
            out.selected = row.selected;
            out.select = function (option) { send({ row: row.id, value: option }); };
            break;
        case "select":
            out.options = row.options.map(function (option) { return [option, option]; });
            out.selected = row.selected;
            out.select = function (option) { send({ row: row.id, value: option }); };
            break;
        case "slider":
            out.value = row.value;
            out.move = function (fraction) { send({ row: row.id, value: fraction }); };
            break;
        case "button":
            out.action = row.action;
            out.run = function () { send({ row: row.id }); };
            break;
        case "progress":
        case "image":
        case "list":
            out.kind = "wide";
            out.control = controls ? controls[row.kind] : null;
            out.data = row;
            out.pick = function (entry) { send({ row: row.id, entry: entry }); };
            break;
        }
        return out;
    });
}

// A section of Settings for each extension that has settings, in the
// Extensions group, named as it is.
function sections(states, send, controls) {
    return Object.keys(states).filter(function (id) {
        return (states[id].settings || []).length > 0;
    }).map(function (id) {
        return {
            id: "user:" + id,
            name: states[id].name,
            group: "extensions",
            icon: "M6.5 2.5h3v2a1.5 1.5 0 0 0 3 0v-2h1v11h-11v-11h1v2a1.5 1.5 0 0 0 3 0z",
            rows: rows(states[id].settings, function (event) { send(id, event); }, controls),
        };
    });
}

// What a permission is, as the person reads it.
function permission(name) {
    if (name === "network")
        return qsTr("the network");
    if (name === "window")
        return qsTr("a window of its own");
    var parts = name.split(":");
    return parts[0] !== "files" ? name
        : parts[2] === "rw" ? qsTr("your %1 folder, to change it").arg(parts[1]) : qsTr("your %1 folder").arg(parts[1]);
}

// The rows that turn each extension there is on and off, in Settings >
// Extensions: what it asks for says itself before it is turned on, and
// turning it on gives it that; one that asks for more than it was given is
// off until the person turns it on again. setOn(id, on, permissions).
function catalogRows(catalog, setOn) {
    return (catalog || []).map(function (entry) {
        if (entry.state === "broken")
            return { label: entry.name, detail: qsTr("Cannot start"), kind: "info" };
        var asked = (entry.permissions || []).map(permission);
        var detail = entry.state === "asks" ? qsTr("Asks for more: %1. Turn it on to allow.").arg(asked.join(", "))
            : asked.length ? (entry.state === "on" ? qsTr("Has %1") : qsTr("Asks for %1")).arg(asked.join(", ")) : "";
        return {
            label: entry.name, detail: detail, kind: "toggle", on: entry.state === "on",
            toggle: function () { setOn(entry.id, entry.state !== "on", entry.permissions || []); },
        };
    });
}
