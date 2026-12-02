.pragma library
// The formats, as the environment that applications start with (Locales.qml).
// Pure, so that tst_locales.qml checks it.

// The categories of a locale that the formats set: dates and times,
// numbers, money, measures, and paper.
var categories = ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"];

// systemd's environment.d file of the formats, such as "pl_PL.UTF-8"; with
// none, only its first line, so that the system's language applies.
function environment(formats) {
    const head = "# Settings > Language & Region > Formats, written by the shell (Locales.qml); changes here are replaced.\n";
    return head + (formats ? categories.map(c => `${c}=${formats}\n`).join("") : "");
}

// A locale's name in Qt's terms, such as "pl_PL" for "pl_PL.UTF-8".
function qtName(locale) {
    return locale.split(".")[0];
}
