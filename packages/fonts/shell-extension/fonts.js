.pragma library
// The person's fonts, as the fontconfig file that puts them first (Fonts.qml).
// Pure, so that tst_fonts.qml checks it.

// Each role: its setting, its name in fontconfig, and the system's font
// (packages/fonts/configuration/52-desktop-fonts.conf).
var roles = [
    { key: "ui", generic: "system-ui", system: "IBM Plex Sans" },
    { key: "sansSerif", generic: "sans-serif", system: "IBM Plex Sans" },
    { key: "serif", generic: "serif", system: "IBM Plex Serif" },
    { key: "monospace", generic: "monospace", system: "IBM Plex Mono" },
];

function escaped(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}

// The fontconfig file of the families chosen, by role key; a role with none
// keeps the system's. Strong (binding="same"), as the system's rules are:
// fontconfig weighs a strong family above a weak one wherever it is.
function rules(chosen) {
    const aliases = roles.filter(r => chosen[r.key]).map(r =>
        `  <alias binding="same">\n    <family>${r.generic}</family>\n`
        + `    <prefer><family>${escaped(chosen[r.key])}</family></prefer>\n  </alias>\n`);
    return '<?xml version="1.0"?>\n<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">\n'
        + "<!-- Settings > Appearance > Fonts, written by the shell (Fonts.qml); changes here are replaced. -->\n"
        + `<fontconfig>\n${aliases.join("")}</fontconfig>\n`;
}

// The families fc-list prints, one a line, each once, sorted.
function families(text) {
    return [...new Set(text.split("\n").map(l => l.trim()).filter(l => l))].sort((a, b) => a.localeCompare(b));
}
