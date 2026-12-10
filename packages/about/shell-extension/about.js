.pragma library
// What the computer is, from what About.qml reads in one go: sections, each
// "--- NAME" and then a program's output (cpu: lscpu -J; memory:
// /proc/meminfo's MemTotal; graphics: lspci -mm of the display controllers;
// secureboot: mokutil --sb-state; cmdline: /proc/cmdline; home: homectl
// inspect --json=short; host: hostnamectl --json=short; dmi: the vendor,
// product name, and version, a line each). Pure, so that tst_about.qml
// checks it.

function sections(text) {
    const result = {};
    let name = "";
    for (const line of text.split("\n")) {
        const header = line.match(/^--- (\w+)$/);
        if (header) {
            name = header[1];
            result[name] = [];
        } else if (name) {
            result[name].push(line);
        }
    }
    for (const key of Object.keys(result))
        result[key] = result[key].join("\n").trim();
    return result;
}

function json(text) {
    try {
        return JSON.parse(text);
    } catch (error) {
        return null;
    }
}

// The model, as its maker sells it: Lenovo writes that in the version, and
// the placeholders that boards leave are no name.
function model(dmi) {
    const blank = v => !v || /^(to be filled|system (product )?name|default string|none|not applicable|o\.e\.m\.)/i.test(v.trim());
    const [vendor, product, version] = dmi.split("\n").map(v => (v ?? "").trim());
    const maker = blank(vendor) ? "" : vendor.replace(/^LENOVO$/, "Lenovo").replace(/^Hewlett-Packard$/, "HP")
        .replace(/\s*(Inc\.?|Corporation|Co\.,? Ltd\.?|GmbH)$/i, "");
    const name = /lenovo/i.test(maker) && !blank(version) ? version : blank(product) ? "" : product;
    // A name that has its maker already, such as "HP 250 G10".
    return (name.startsWith(maker) ? name : [maker, name].filter(p => p).join(" ")) || "Unknown";
}

// The processor's name and how many threads it runs, from lscpu -J.
function processor(text) {
    const fields = {};
    for (const entry of json(text)?.lscpu ?? [])
        fields[entry.field.replace(/:$/, "")] = entry.data;
    const name = (fields["Model name"] ?? "").replace(/\((R|TM)\)/g, "").replace(/\s+/g, " ").replace(/ CPU @.*$/, "").trim();
    return name ? `${name}${fields["CPU(s)"] ? ` × ${fields["CPU(s)"]}` : ""}` : "Unknown";
}

// The memory, from MemTotal in kB, in whole gigabytes as it is sold.
function memory(text) {
    const kb = Number((text.match(/MemTotal:\s+(\d+)/) ?? [])[1] ?? 0);
    return kb ? `${Math.round(kb * 1024 / 1e9)} GB` : "Unknown";
}

// The display controllers, by maker and name, from lspci -mm: each
// `SLOT "CLASS" "VENDOR" "DEVICE" ...`; a device's marketing name is in
// brackets.
function graphics(text) {
    const short = v => (v.match(/\[(AMD)\/ATI\]/) ?? [])[1] ?? v.replace(/\s*(Corporation|Inc\.?|Co\.,? Ltd\.?)$/i, "").split(",")[0];
    const names = text.split("\n").map(line => {
        const fields = [];
        const quoted = /"([^"]*)"/g;
        for (let m = quoted.exec(line); m; m = quoted.exec(line))
            fields.push(m[1]);
        if (fields.length < 3)
            return "";
        const device = (fields[2].match(/\[([^\]]+)\]\s*$/) ?? [])[1] ?? fields[2];
        return `${short(fields[1])} ${device}`;
    }).filter(n => n);
    return names.length ? names.join(", ") : "Unknown";
}

// Whether Secure Boot is on, from mokutil: "On", "Off", or "" when the
// firmware has none.
function secureBoot(text) {
    return /SecureBoot enabled/.test(text) ? "On" : /SecureBoot disabled/.test(text) ? "Off" : "";
}

// Whether the system booted sealed: its files' digest on the kernel's
// command line, in the signed boot image, so every file is checked as it is
// read.
function sealed(cmdline) {
    return /(^|\s)composefs=\S+/.test(cmdline);
}

// How the person's home is kept, from homectl: encrypted with LUKS, or "".
function homeEncrypted(text) {
    return json(text)?.storage === "luks";
}

// The device's name: its pretty name, or else its host name.
function deviceName(text) {
    const host = json(text) ?? {};
    return host.PrettyHostname || host.StaticHostname || host.Hostname || "";
}

// A size in bytes as people read it, such as "12.4 GB".
function size(bytes) {
    if (bytes >= 1e12)
        return `${(bytes / 1e12).toFixed(1)} TB`;
    if (bytes >= 1e9)
        return `${(bytes / 1e9).toFixed(1)} GB`;
    if (bytes >= 1e6)
        return `${Math.round(bytes / 1e6)} MB`;
    return bytes > 0 ? `${Math.max(1, Math.round(bytes / 1e3))} kB` : "Nothing";
}

// Whether the room left at LEVEL (ok, low, critical, full; home-sizes state)
// is worth a notification, when TOLD was the last level told: only as it
// gets worse.
var levels = ["ok", "low", "critical", "full"];
function warns(level, told) {
    return levels.indexOf(level) > levels.indexOf(told);
}

// The last level told after reading LEVEL: back to ok once the room is fine,
// so that running low again is told again.
function told(level, told) {
    if (level === "ok")
        return "ok";
    return warns(level, told) ? level : told;
}
