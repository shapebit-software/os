.pragma library
// The people who use the computer, as systemd-homed keeps them (Users.qml).
// Pure, so that tst_users.qml checks it.

// userdbctl --json=short user --disposition=regular: a JSON record a line,
// or an array. Returns [{ user, name, admin, groups, homed }], by name.
function parse(text) {
    let records = [];
    const trimmed = text.trim();
    if (trimmed.startsWith("[")) {
        try {
            records = JSON.parse(trimmed);
        } catch (error) {
            records = [];
        }
    } else {
        for (const line of trimmed.split("\n")) {
            try {
                records.push(JSON.parse(line.replace(/^\x1e/, "")));
            } catch (error) {
                continue;
            }
        }
    }
    return records.filter(r => r?.userName).map(r => ({
        user: r.userName,
        name: r.realName || r.userName,
        groups: r.memberOf ?? [],
        admin: (r.memberOf ?? []).includes("wheel"),
        homed: r.service === "io.systemd.Home",
    })).sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
}

// The groups a person is in once made an administrator or not.
function groupsFor(groups, admin) {
    const others = groups.filter(g => g !== "wheel");
    return admin ? [...others, "wheel"] : others;
}

// The room a new home can have on a disk of `total` bytes with `free` bytes
// free: what is left after the room that updates need, as the installer
// keeps it (installer/backend/disks.cpp, reserveSize), the system's own
// counted at 16 GiB; 0 when less than 8 GiB would be left.
var gib = 1024 * 1024 * 1024;
function room(total, free) {
    const steady = 24 * gib + Math.min(Math.max(total / 50, 4 * gib), 16 * gib);
    const reserve = Math.max(64 * gib, steady + Math.max(16 * gib, 2 * 16 * gib));
    const left = free - reserve;
    return left >= 8 * gib ? Math.floor(left / gib) * gib : 0;
}

// A user name from a full name: its first word, in lowercase Latin letters,
// digits, and dashes, starting with a letter, as homectl takes it, and not
// one that is taken.
function userName(name, taken) {
    const plain = (name.trim().split(/\s+/)[0] ?? "").normalize("NFD").replace(/[̀-ͯ]/g, "")
        .toLowerCase().replace(/ł/g, "l").replace(/[^a-z0-9-]/g, "").replace(/^[^a-z]+/, "").slice(0, 31);
    if (!plain)
        return "";
    let result = plain, n = 2;
    while (taken.includes(result))
        result = `${plain}${n++}`;
    return result;
}
