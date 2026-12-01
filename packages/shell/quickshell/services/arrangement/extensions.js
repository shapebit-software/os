.pragma library
// What extensions add to the shell (Extension.qml), merged into the shell's own:
// Settings' sections, its sidebar's groups, its pages, and the keyboard
// shortcuts; and what is wrong in what they add (problems). Pure, so that
// tst_extensions.qml checks it.

// The rows that extensions add to sections and pages not theirs: {id: rows}.
function rows(extensions) {
    const result = {};
    for (const extension of extensions) {
        for (const [id, added] of Object.entries(extension.rows ?? {}))
            result[id] = (result[id] ?? []).concat(added);
    }
    return result;
}

// Those of `list`, {id: rows} or [{id, rows}], with the rows extensions add to
// each, after its own.
function withRows(list, added) {
    const add = (id, own) => added[id] ? (own ?? []).concat(added[id]) : own;
    if (Array.isArray(list))
        return list.map(s => added[s.id] ? Object.assign({}, s, { rows: add(s.id, s.rows) }) : s);
    const result = {};
    for (const [id, own] of Object.entries(list))
        result[id] = add(id, own);
    return result;
}

// The shell's sections, then each extension's, with the rows extensions add.
function sections(own, extensions) {
    return withRows(own.concat(...extensions.map(f => f.sections ?? [])), rows(extensions));
}

// The sidebar's groups, [[id]], from the shell's own, {name: [id]}, with each
// extension's sections in theirs: in the group named `group` (the last when
// there is none, or no such), before section `before`, after section `after`,
// or last.
function groups(own, extensions) {
    const names = Object.keys(own);
    const result = names.map(name => own[name].slice());
    for (const extension of extensions) {
        for (const section of extension.sections ?? []) {
            const index = names.indexOf(section.group);
            const group = result[index >= 0 ? index : result.length - 1];
            const before = section.before ? group.indexOf(section.before) : -1;
            const after = section.after ? group.indexOf(section.after) : -1;
            group.splice(before >= 0 ? before : after >= 0 ? after + 1 : group.length, 0, section.id);
        }
    }
    return result;
}

// The pages, as Settings keeps them: {id: [title, section]}.
function pages(own, extensions) {
    const result = Object.assign({}, own);
    for (const extension of extensions) {
        for (const [id, page] of Object.entries(extension.pages ?? {}))
            result[id] = [page.title, page.section];
    }
    return result;
}

// The pages that are rows, as a section's: {id: rows}.
function pageRows(own, extensions) {
    const result = Object.assign({}, own);
    for (const extension of extensions) {
        for (const [id, page] of Object.entries(extension.pages ?? {})) {
            if (page.rows)
                result[id] = page.rows;
        }
    }
    return withRows(result, rows(extensions));
}

// The pages of their own, which Settings loads: [{id, component}].
function pageComponents(extensions) {
    const result = [];
    for (const extension of extensions) {
        for (const [id, page] of Object.entries(extension.pages ?? {})) {
            if (page.component)
                result.push({ id: id, component: page.component });
        }
    }
    return result;
}

// Whether an extension loads, by its name: one the shell needs always does;
// another, unless the person turned it off, and not in safe mode.
function loads(name, essential, off, safe) {
    return essential.includes(name) || !safe && !off.includes(name);
}

// A function of an extension's that the shell calls, such as a tap or a
// shortcut, which throws nothing: what it throws goes to `report` as
// "NAME: WHAT: error", and it returns undefined.
function guarded(owner, what, fn, report) {
    return function (...args) {
        try {
            return fn(...args);
        } catch (error) {
            report(`${owner}: ${what}: ${error}`);
            return undefined;
        }
    };
}

// The bars' items that extensions add: {id: {label, icon, component, ...}},
// their taps guarded.
function items(extensions, report) {
    const result = {};
    for (const extension of extensions) {
        for (const [id, item] of Object.entries(extension.items ?? {}))
            result[id] = typeof item?.tap === "function"
                ? Object.assign({}, item, { tap: guarded(extension.name, `item "${id}"`, item.tap, report ?? (() => {})) })
                : item;
    }
    return result;
}

// Welcome's steps, the shell's own (`own`) and extensions', by their order,
// then the extensions': [{ id, order, ... }].
function welcome(own, extensions) {
    return own.concat(...extensions.map(f => f.welcome ?? []))
        .map((step, i) => [step.order ?? Infinity, i, step])
        .sort((x, y) => x[0] - y[0] || x[1] - y[1])
        .map(x => x[2]);
}

// What every extension is doing now, in the extensions' order.
function activity(extensions) {
    return [].concat(...extensions.map(f => f.activity ?? []));
}

// The portal requests that extensions answer: {name: handler}.
function portals(extensions) {
    return Object.assign({}, ...extensions.map(f => f.portals ?? {}));
}

// What one extension does for others, by name, or null: the first that
// does; a function of it guarded.
function provided(extensions, name, report) {
    const owner = extensions.find(f => (f.provides ?? {})[name]);
    const value = owner ? owner.provides[name] : null;
    return typeof value === "function" ? guarded(owner.name, `provided "${name}"`, value, report ?? (() => {})) : value;
}

// The keyboard shortcuts that extensions answer: {name: function} or {name:
// {run, whileLocked}}, each run guarded; a later extension's takes a name
// over an earlier one's.
function shortcuts(extensions, report) {
    const result = {};
    for (const extension of extensions) {
        for (const [name, answer] of Object.entries(extension.shortcuts ?? {})) {
            const run = typeof answer === "function" ? answer : answer?.run;
            if (typeof run !== "function")
                continue;
            result[name] = { run: guarded(extension.name, `shortcut "${name}"`, run, report ?? (() => {})),
                             whileLocked: answer.whileLocked ?? false };
        }
    }
    return result;
}

// The keys that each kind of thing an extension adds may have, as Extension.qml
// says; any other is a mistake, such as a misspelled one, that would do
// nothing.
const keys = {
    section: ["id", "name", "icon", "rows", "group", "before", "after", "component", "wide"],
    page: ["title", "section", "rows", "component"],
    item: ["label", "icon", "component", "panel", "tap", "place", "kind", "needed", "apart", "sample", "options", "keepsOpen", "required"],
    step: ["id", "order", "title", "text", "component", "choices", "reset", "online", "shown", "waiting"],
};

// What is wrong in what extensions add, beside the shell's own (`own`:
// { sections: [id], groups: [name], pages: [id], steps: [id], items: [id],
// bars: [name], required: [name] }), each a sentence that names the
// extension: a key that no such thing has, a group or a bar that is not
// there, a place that is not on a bar, a widget at half size, and a name that
// two take, which one would lose; and what the shell needs that no extension
// provides.
function problems(own, extensions) {
    const result = [];
    const taken = { section: {}, page: {}, item: {}, shortcut: {}, provided: {}, step: {} };
    for (const id of own.sections ?? [])
        taken.section[id] = "the shell";
    for (const id of own.pages ?? [])
        taken.page[id] = "the shell";
    for (const id of own.steps ?? [])
        taken.step[id] = "the shell";
    for (const id of own.items ?? [])
        taken.item[id] = "the shell";
    const placed = (extension, id, item) => {
        const place = item.place ?? {};
        if (own.bars && place.bar !== undefined && !own.bars.includes(place.bar))
            result.push(`${extension.name}: item "${id}" is placed on no bar "${place.bar}"`);
        if (place.align !== undefined && !["start", "center", "end"].includes(place.align))
            result.push(`${extension.name}: item "${id}" aligns at no "${place.align}"`);
        if (place.size === "half" && item.kind === "widget")
            result.push(`${extension.name}: item "${id}" is a widget, which cannot be half size`);
    };
    const check = (extension, kind, name, value) => {
        if (taken[kind][name] !== undefined)
            result.push(`${extension.name}: ${kind} "${name}" is ${taken[kind][name]}'s too`);
        else
            taken[kind][name] = extension.name;
        for (const key of Object.keys(value ?? {}).filter(k => keys[kind] && !keys[kind].includes(k)))
            result.push(`${extension.name}: ${kind} "${name}" has no key "${key}"`);
    };
    for (const extension of extensions) {
        for (const section of extension.sections ?? []) {
            check(extension, "section", section.id, section);
            if (section.group !== undefined && !(own.groups ?? []).includes(section.group))
                result.push(`${extension.name}: section "${section.id}" names no group "${section.group}"`);
        }
        for (const [id, page] of Object.entries(extension.pages ?? {}))
            check(extension, "page", id, page);
        for (const [name, item] of Object.entries(extension.items ?? {})) {
            check(extension, "item", name, item);
            placed(extension, name, item);
        }
        for (const name of Object.keys(extension.shortcuts ?? {}))
            check(extension, "shortcut", name);
        for (const name of Object.keys(extension.provides ?? {}))
            check(extension, "provided", name);
        for (const step of extension.welcome ?? [])
            check(extension, "step", step.id, step);
    }
    for (const name of own.required ?? []) {
        if (taken.provided[name] === undefined)
            result.push(`nothing provides "${name}"`);
    }
    return result;
}
