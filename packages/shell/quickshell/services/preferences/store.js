// Settings as defaults and changes, for SettingsFile.qml, and the unit test
// tst_store.qml, beside it. An extension's defaults are its defaults.json
// beside its QML; the person's file holds only what differs
// from them. Objects merge key by key; anything else, arrays too, is
// replaced; null in the changes takes a key of the defaults away. Each
// function returns new values and changes none it is given.
.pragma library

function copy(value) {
    return value === undefined ? undefined : JSON.parse(JSON.stringify(value));
}

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value);
}

function same(a, b) {
    return JSON.stringify(a) === JSON.stringify(b);
}

// What applies: the defaults with the changes over them.
function merge(defaults, changes) {
    const result = isObject(defaults) ? copy(defaults) : {};
    if (!isObject(changes))
        return result;
    for (const key of Object.keys(changes)) {
        const value = changes[key];
        if (value === null)
            delete result[key];
        else if (isObject(value) && isObject(result[key]))
            result[key] = merge(result[key], value);
        else
            result[key] = copy(value);
    }
    return result;
}

// What differs from the defaults: only that is kept. A key of an object in
// the defaults that the value lacks is null; at the top, where the value is
// every setting, a key it lacks is one it does not have.
function diff(value, defaults, nested) {
    const result = {};
    const base = isObject(defaults) ? defaults : {};
    for (const key of Object.keys(value)) {
        if (isObject(value[key]) && isObject(base[key])) {
            const inner = diff(value[key], base[key], true);
            if (Object.keys(inner).length)
                result[key] = inner;
        } else if (!same(value[key], base[key])) {
            result[key] = copy(value[key]);
        }
    }
    if (nested) {
        for (const key of Object.keys(base)) {
            if (!(key in value))
                result[key] = null;
        }
    }
    return result;
}

// The settings a JsonAdapter holds, as plain values: its properties, but
// objectName and its signals.
function snapshot(adapter) {
    const result = {};
    for (const key in adapter) {
        if (key !== "objectName" && typeof adapter[key] !== "function")
            result[key] = copy(adapter[key]);
    }
    return result;
}

// A file's text as an object; anything else, such as no file, is empty.
function parse(text) {
    try {
        const value = JSON.parse(text);
        return isObject(value) ? value : {};
    } catch (error) {
        return {};
    }
}

// The changes without the keys named.
function without(changes, keys) {
    const result = copy(changes);
    for (const key of keys)
        delete result[key];
    return result;
}

// The names of the settings files in use, one each (SettingsFile.qml): a
// second of one name would overwrite the first's.
var claimed = {};

// Takes a name for a settings file; false when another has it.
function claim(name) {
    if (claimed[name])
        return false;
    claimed[name] = true;
    return true;
}

function release(name) {
    delete claimed[name];
}
