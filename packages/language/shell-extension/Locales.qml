// The system's language, such as "en_GB.UTF-8", which the login screen and
// new people get, and those installed, which Settings > Language & Region
// changes through localectl, asking for an administrator; read again
// whenever Settings opens. And the person's language and formats, how dates,
// times, numbers, money, and measures read: the shell's at once,
// applications' from the next sign-in, through systemd's environment.d
// (locales.js).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ShapeBit.Translations
import qs.services
import qs.language
import "locales.js" as Logic

Singleton {
    id: locales

    property string system
    property list<string> installed
    // The installed locales of the languages the shell has catalogs of,
    // which a person can choose as their language.
    readonly property list<string> translated: Logic.translated(installed, Translations.languages)
    // Those languages, one locale each (locales.js), as Settings offers them.
    readonly property list<string> languages: Logic.languageChoices(installed, Translations.languages, system)
    // The person's language, a locale such as "bg_BG.UTF-8", or empty as the
    // system's.
    readonly property string language: LanguageSettings.language
    // Every installed locale by its own name, sorted, as Settings offers
    // them for the formats: made once, as glibc's langpacks bring hundreds.
    readonly property var formatChoices: installed.map(l => [nameOf(l), l]).sort((a, b) => a[0].localeCompare(b[0]))
    // The person's formats, or else their language, or the system's, as Qt
    // names it, such as "pl_PL", for what the shell shows.
    readonly property string formats: LanguageSettings.formats
    readonly property string formatsName: Logic.qtName(formats || language || system || Qt.locale().name)
    readonly property var formatsLocale: Qt.locale(formatsName)
    // Today, a time, a number, and the measures, as the formats write them.
    function preview(): string {
        const now = new Date();
        const metric = formatsLocale.measurementSystem === Locale.MetricSystem;
        return `${now.toLocaleDateString(formatsLocale, Locale.LongFormat)} · ${now.toLocaleTimeString(formatsLocale, Locale.ShortFormat)} · `
            + `${Number(1234.56).toLocaleString(formatsLocale, "f", 2)} · ${metric ? qsTr("metric") : qsTr("imperial")}`;
    }
    // As the settings load (LanguageSettings.qml), and as they change.
    function apply() {
        applyLanguage();
        applyFormats();
    }
    function applyFormats() {
        write(formatsWriter, "formats.conf", Logic.environment(formats));
    }
    // The shell's words switch at once; with no language of the person's
    // own, to the system's, once it is known, as the session started with
    // it (packages/language). A change of the layout's direction reloads the
    // shell once language.conf is written (locales.js), behind a cover
    // (LanguageCover.qml): `switching` is the locale switched to until the
    // new shell has settled.
    property string catalog
    property bool reloads
    property alias switching: kept.switching
    PersistentProperties {
        id: kept
        reloadableId: "languageSwitch"

        property string switching
    }
    function applyLanguage() {
        write(languageWriter, "language.conf", Logic.languageEnvironment(language));
        const next = Logic.nextCatalog(catalog, language || system, Translations.languages);
        reloads = next.reloads;
        catalog = next.catalog;
        if (reloads)
            switching = language || system || "en";
        else if (next.catalog && next.catalog !== Logic.unknown)
            Translations.language = next.catalog;
    }
    onFormatsChanged: applyFormats()
    onLanguageChanged: applyLanguage()
    Component.onCompleted: {
        if (switching)
            settled.start();
    }
    // The cover is drawn before the shell reloads, and lifts a moment
    // after the new one has started.
    Timer {
        id: reload
        interval: 200
        onTriggered: Quickshell.reload(false)
    }
    Timer {
        id: settled
        interval: 800
        onTriggered: locales.switching = ""
    }

    // A file of systemd's environment.d, which the session's programs start
    // with; its folder may not be there yet.
    readonly property string environment: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/environment.d"
    function write(writer: Process, name: string, text: string) {
        writer.command = ["sh", "-c", 'mkdir -p "${1%/*}" && printf %s "$2" >"$1"', "sh", `${environment}/${name}`, text];
        writer.running = true;
    }
    Process {
        id: formatsWriter
    }
    Process {
        id: languageWriter
        onRunningChanged: {
            if (!running && locales.reloads)
                reload.start();
        }
    }

    // The choice of the languages that a locale is in.
    function choiceOf(locale: string): string {
        return Logic.choiceOf(locale, languages, Translations.languages);
    }

    // A language by its own name, such as "polski".
    function languageName(locale: string): string {
        return Qt.locale(locale.split(".")[0]).nativeLanguageName || locale;
    }

    // A locale by its own language's name, such as "polski (Polska)".
    function nameOf(locale: string): string {
        const qt = Qt.locale(locale.split(".")[0]);
        return qt.nativeTerritoryName ? `${qt.nativeLanguageName} (${qt.nativeTerritoryName})` : qt.nativeLanguageName || locale;
    }

    // Sets the system's language; then reads it again.
    function set(locale: string) {
        setter.command = ["localectl", "set-locale", "LANG=" + locale];
        setter.running = true;
    }

    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (!Settings.openOn)
                return;
            reader.running = true;
            if (!locales.installed.length)
                lister.running = true;
        }
    }

    // localectl status prints "System Locale: LANG=en_GB.UTF-8".
    Process {
        id: reader
        command: ["localectl", "status"]
        stdout: StdioCollector {
            onStreamFinished: locales.system = (text.match(/LANG=(\S+)/) ?? [])[1] ?? ""
        }
    }
    // glibc's own list, which needs no systemd: localectl runs only where
    // systemd is the first process, so not in the simulator.
    Process {
        id: lister
        command: ["locale", "-a"]
        stdout: StdioCollector {
            onStreamFinished: locales.installed = Logic.installedLocales(text)
        }
    }
    Process {
        id: setter
        onRunningChanged: {
            if (!running)
                reader.running = true;
        }
    }
}
