.pragma library
// The apps that open each kind of file or link by default, as `gio mime`
// says (DefaultApps.qml). Pure, so that tst_defaults.qml checks it.

// The kinds Settings > Apps > Default apps offers, each by the MIME types it
// sets; the first is the one read.
var kinds = [
    { name: QT_TRANSLATE_NOOP("defaults", "Browser"), detail: QT_TRANSLATE_NOOP("defaults", "Web pages and links"), types: ["x-scheme-handler/https", "x-scheme-handler/http", "text/html"] },
    { name: QT_TRANSLATE_NOOP("defaults", "Email"), detail: QT_TRANSLATE_NOOP("defaults", "Email addresses that you click"), types: ["x-scheme-handler/mailto"] },
    { name: QT_TRANSLATE_NOOP("defaults", "Music"), detail: QT_TRANSLATE_NOOP("defaults", "Songs and other sound"), types: ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-wav", "audio/mp4"] },
    { name: QT_TRANSLATE_NOOP("defaults", "Videos"), detail: QT_TRANSLATE_NOOP("defaults", "Films and clips"), types: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime"] },
    { name: QT_TRANSLATE_NOOP("defaults", "Photos"), detail: QT_TRANSLATE_NOOP("defaults", "Pictures"), types: ["image/jpeg", "image/png", "image/webp", "image/gif", "image/heic"] },
    { name: QT_TRANSLATE_NOOP("defaults", "PDF"), detail: QT_TRANSLATE_NOOP("defaults", "Documents to read and print"), types: ["application/pdf"] },
];

// `gio mime` of each type, run with LC_ALL=C: "--- TYPE", then "Default
// application for “TYPE”: ID.desktop", "Registered applications:" and its
// apps, a tab before each. Returns { TYPE: { current, apps } }, desktop IDs
// without ".desktop", each app once.
function parse(text) {
    const result = {};
    let type = "", listing = false;
    for (const line of text.split("\n")) {
        const header = line.match(/^--- (\S+)$/);
        if (header) {
            type = header[1];
            result[type] = { current: "", apps: [] };
            listing = false;
            continue;
        }
        if (!type)
            continue;
        const current = line.match(/^Default application for .*: (\S+)\.desktop$/);
        if (current)
            result[type].current = current[1];
        else if (/^Registered applications:/.test(line))
            listing = true;
        else if (/^\S/.test(line))
            listing = false;
        else if (listing && line.trim().endsWith(".desktop")) {
            const id = line.trim().slice(0, -".desktop".length);
            if (!result[type].apps.includes(id))
                result[type].apps.push(id);
        }
    }
    return result;
}
