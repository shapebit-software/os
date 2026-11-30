.pragma library
// What features add to the shell (Feature.qml), merged into the shell's own:
// Settings' sections, its sidebar's groups, its pages, and the keyboard
// shortcuts; and what is wrong in what they add (problems). Pure, so that
// tst_features.qml checks it.

// The rows that features add to sections and pages not theirs: {id: rows}.
function rows(features) {
    const result = {};
    for (const feature of features) {
        for (const [id, added] of Object.entries(feature.rows ?? {}))
            result[id] = (result[id] ?? []).concat(added);
    }
    return result;
}

// Those of `list`, {id: rows} or [{id, rows}], with the rows features add to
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

// The shell's sections, then each feature's, with the rows features add.
function sections(own, features) {
    return withRows(own.concat(...features.map(f => f.sections ?? [])), rows(features));
}

// The sidebar's groups, [[id]], from the shell's own, {name: [id]}, with each
// feature's sections in theirs: in the group named `group` (the last when
// there is none, or no such), before section `before`, after section `after`,
// or last.
function groups(own, features) {
    const names = Object.keys(own);
    const result = names.map(name => own[name].slice());
    for (const feature of features) {
        for (const section of feature.sections ?? []) {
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
function pages(own, features) {
    const result = Object.assign({}, own);
    for (const feature of features) {
        for (const [id, page] of Object.entries(feature.pages ?? {}))
            result[id] = [page.title, page.section];
    }
    return result;
}

// The pages that are rows, as a section's: {id: rows}.
function pageRows(own, features) {
    const result = Object.assign({}, own);
    for (const feature of features) {
        for (const [id, page] of Object.entries(feature.pages ?? {})) {
            if (page.rows)
                result[id] = page.rows;
        }
    }
    return withRows(result, rows(features));
}

// The pages of their own, which Settings loads: [{id, component}].
function pageComponents(features) {
    const result = [];
    for (const feature of features) {
        for (const [id, page] of Object.entries(feature.pages ?? {})) {
            if (page.component)
                result.push({ id: id, component: page.component });
        }
    }
    return result;
}

// The bars' items that features add: {name: {icon, component}}.
function items(features) {
    return Object.assign({}, ...features.map(f => f.items ?? {}));
}

// The quick actions that features add, by their order, then the features':
// [{name, icon, order, tap}].
function actions(features) {
    return [].concat(...features.map(f => f.actions ?? []))
        .map((action, i) => [action.order ?? Infinity, i, action])
        .sort((x, y) => x[0] - y[0] || x[1] - y[1])
        .map(x => x[2]);
}

// Welcome's steps, the shell's own (`own`) and features', by their order,
// then the features': [{ id, order, ... }].
function welcome(own, features) {
    return own.concat(...features.map(f => f.welcome ?? []))
        .map((step, i) => [step.order ?? Infinity, i, step])
        .sort((x, y) => x[0] - y[0] || x[1] - y[1])
        .map(x => x[2]);
}

// What every feature is doing now, in the features' order.
function activity(features) {
    return [].concat(...features.map(f => f.activity ?? []));
}

// The portal requests that features answer: {name: handler}.
function portals(features) {
    return Object.assign({}, ...features.map(f => f.portals ?? {}));
}

// What one feature does for others, by name, or null: the first that does.
function provided(features, name) {
    return features.map(f => (f.provides ?? {})[name]).find(f => f) ?? null;
}

// The keyboard shortcuts that features answer: {name: function}; a later
// feature's takes a name over an earlier one's.
function shortcuts(features) {
    return Object.assign({}, ...features.map(f => f.shortcuts ?? {}));
}

// The keys that each kind of thing a feature adds may have, as Feature.qml
// says; any other is a mistake, such as a misspelled one, that would do
// nothing.
const keys = {
    section: ["id", "name", "icon", "rows", "group", "before", "after", "component", "wide"],
    page: ["title", "section", "rows", "component"],
    item: ["label", "icon", "component"],
    action: ["name", "icon", "order", "tap"],
    step: ["id", "order", "title", "text", "component", "choices", "reset", "online", "shown", "waiting"],
};

// What is wrong in what features add, beside the shell's own (`own`:
// { sections: [id], groups: [name], pages: [id], steps: [id] }), each a sentence that
// names the feature: a key that no such thing has, a group that is not
// there, and a name that two take, which one would lose.
function problems(own, features) {
    const result = [];
    const taken = { section: {}, page: {}, item: {}, action: {}, shortcut: {}, provided: {}, step: {} };
    for (const id of own.sections ?? [])
        taken.section[id] = "the shell";
    for (const id of own.pages ?? [])
        taken.page[id] = "the shell";
    for (const id of own.steps ?? [])
        taken.step[id] = "the shell";
    const check = (feature, kind, name, value) => {
        if (taken[kind][name] !== undefined)
            result.push(`${feature.name}: ${kind} "${name}" is ${taken[kind][name]}'s too`);
        else
            taken[kind][name] = feature.name;
        for (const key of Object.keys(value ?? {}).filter(k => keys[kind] && !keys[kind].includes(k)))
            result.push(`${feature.name}: ${kind} "${name}" has no key "${key}"`);
    };
    for (const feature of features) {
        for (const section of feature.sections ?? []) {
            check(feature, "section", section.id, section);
            if (section.group !== undefined && !(own.groups ?? []).includes(section.group))
                result.push(`${feature.name}: section "${section.id}" names no group "${section.group}"`);
        }
        for (const [id, page] of Object.entries(feature.pages ?? {}))
            check(feature, "page", id, page);
        for (const [name, item] of Object.entries(feature.items ?? {}))
            check(feature, "item", name, item);
        for (const action of feature.actions ?? [])
            check(feature, "action", action.name, action);
        for (const name of Object.keys(feature.shortcuts ?? {}))
            check(feature, "shortcut", name);
        for (const name of Object.keys(feature.provides ?? {}))
            check(feature, "provided", name);
        for (const step of feature.welcome ?? [])
            check(feature, "step", step.id, step);
    }
    return result;
}
