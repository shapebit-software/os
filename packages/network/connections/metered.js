.pragma library
// Which saved Wi-Fi networks are metered, as nmcli reads them
// (Connectivity.qml). Pure, so that tst_metered.qml checks it.

// Each line: a connection's UUID, its connection.metered, and its SSID,
// apart by tabs, such as "3f2c…\tyes\tCafe"; nmcli escapes a colon in the
// SSID. Returns { ssid: { uuid, metered } }, metered only when the person
// said so; "unknown" is NetworkManager's guess.
function parse(text) {
    const result = {};
    for (const line of text.split("\n")) {
        const fields = line.split("\t");
        if (fields.length < 3 || !fields[2])
            continue;
        result[fields.slice(2).join("\t").replace(/\\:/g, ":")] = { uuid: fields[0], metered: fields[1] === "yes" };
    }
    return result;
}
