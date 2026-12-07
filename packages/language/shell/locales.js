.pragma library
// The person's language and formats, as the environment that applications
// start with, and the shell's language (Locales.qml). Pure, so that
// tst_locales.qml checks it.

// The categories of a locale that the formats set: dates and times,
// numbers, money, measures, and paper.
var categories = ["LC_TIME", "LC_NUMERIC", "LC_MONETARY", "LC_MEASUREMENT", "LC_PAPER"];

// systemd's environment.d file of the formats, such as "pl_PL.UTF-8"; with
// none, only its first line, so that the language's apply.
function environment(formats) {
    const head = "# Settings > Language & Region > Formats, written by the shell (Locales.qml); changes here are replaced.\n";
    return head + (formats ? categories.map(c => `${c}=${formats}\n`).join("") : "");
}

// The names a locale's catalogs go by, most exact first, as gettext looks
// them up: "bg_BG.UTF-8" is "bg_BG", then "bg"; C has none.
function candidates(locale) {
    const name = locale.split(".")[0].split("@")[0];
    if (!name || name === "C" || name === "POSIX")
        return [];
    return name.includes("_") ? [name, name.split("_")[0]] : [name];
}

// systemd's environment.d file of the person's language, such as
// "bg_BG.UTF-8": the locale, the messages' locale, which .desktop names
// follow, and gettext's order to look for translations in, ending in English;
// with none, only its first line, so that the system's language applies.
function languageEnvironment(locale) {
    const head = "# Settings > Language & Region > Language, written by the shell (Locales.qml); changes here are replaced.\n";
    if (!locale)
        return head;
    const order = candidates(locale).filter(c => c !== "en").concat("en").join(":");
    return head + `LANG=${locale}\nLC_MESSAGES=${locale}\nLANGUAGE=${order}\n`;
}

// The shell's catalogs for a locale, as the module Translations names them:
// the first of its candidates that there are catalogs of, or else English.
function catalog(locale, languages) {
    return candidates(locale).find(c => c === "en" || languages.includes(c)) ?? "en";
}

// The shell's catalog for a language, locale, after the one before, and
// whether the shell reloads for it: only for a change of the layout's
// direction, which every window is laid out in as it is made, and Arabic's
// way of writing numbers and dates; words switch in place. The first known
// is the one the shell started in; a locale not known yet, empty, is the
// system's: before any catalog is known, the settings still loading,
// nothing changes; after one, it is unknown, which Translations works out
// as it starts again, as it reads language.conf.
var unknown = "system";
function nextCatalog(before, locale, languages) {
    if (!locale)
        return before ? { catalog: unknown, reloads: before !== unknown } : { catalog: "", reloads: false };
    const chosen = catalog(locale, languages);
    const changed = before !== "" && before !== chosen;
    return { catalog: chosen, reloads: changed && (before === unknown || rightToLeft(before) !== rightToLeft(chosen)) };
}

function rightToLeft(catalog) {
    return Qt.locale(catalog).textDirection === Qt.RightToLeft;
}

// The UTF-8 locales installed, as glibc's `locale -a` lists them, named as
// localectl names them: "pl_PL.utf8" is "pl_PL.UTF-8"; C and the other
// encodings are left out.
function installedLocales(text) {
    return text.split("\n").map(l => l.trim().match(/^([a-z]{2,3}_[A-Z]{2})\.utf8$/)?.[1])
        .filter(l => l).map(l => l + ".UTF-8");
}

// The locale a language is when chosen alone, as the region most of its
// speakers live in has it; Spanish as Spain's, whose the catalogs are.
var mainLocales = { en: "en_US.UTF-8", zh_CN: "zh_CN.UTF-8", es: "es_ES.UTF-8", ar: "ar_EG.UTF-8", fr: "fr_FR.UTF-8",
                    ru: "ru_RU.UTF-8", pt_BR: "pt_BR.UTF-8", id: "id_ID.UTF-8", ja: "ja_JP.UTF-8", ko: "ko_KR.UTF-8",
                    tr: "tr_TR.UTF-8", de: "de_DE.UTF-8", it: "it_IT.UTF-8", pl: "pl_PL.UTF-8", bg: "bg_BG.UTF-8" };

// The languages to choose from, one locale each: one language, one choice,
// as its catalogs are; the region is the formats'. The system's locale where
// it is of the language, else the language's main locale, else the first
// installed; a language with no locale installed is left out.
function languageChoices(installed, languages, system) {
    const offered = [];
    for (const language of ["en", ...languages.filter(l => l !== "en")]) {
        const of = installed.filter(l => catalog(l, languages) === language);
        const chosen = of.includes(system) ? system : of.includes(mainLocales[language]) ? mainLocales[language] : of[0];
        if (chosen)
            offered.push(chosen);
    }
    return offered;
}

// Of the choices, the one in the same language as a locale, such as
// "en_US.UTF-8" for "en_GB.UTF-8"; or the locale itself, as none is.
function choiceOf(locale, offered, languages) {
    return offered.find(o => catalog(o, languages) === catalog(locale, languages)) ?? locale;
}

// The locales installed in languages that there are catalogs of.
function translated(installed, languages) {
    return installed.filter(l => catalog(l, languages) !== "en" || candidates(l).includes("en"));
}

// A locale's name in Qt's terms, such as "pl_PL" for "pl_PL.UTF-8".
function qtName(locale) {
    return locale.split(".")[0];
}
