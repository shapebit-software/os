// The system's language, such as "en_GB.UTF-8", and those installed, which
// Settings > Language & Region changes through localectl, asking for an
// administrator; read again whenever Settings opens. And the person's
// formats, how dates, times, numbers, money, and measures read: the shell's
// at once, applications' from the next sign-in, through systemd's
// environment.d (locales.js).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.language
import "locales.js" as Logic

Singleton {
    id: locales

    property string system
    property list<string> installed
    // The person's formats, or else the system's language, as Qt names it,
    // such as "pl_PL", for what the shell shows.
    readonly property string formats: LanguageSettings.formats
    readonly property string formatsName: Logic.qtName(formats || system || Qt.locale().name)
    readonly property var formatsLocale: Qt.locale(formatsName)
    // Today, a time, a number, and the measures, as the formats write them.
    function preview(): string {
        const now = new Date();
        const metric = formatsLocale.measurementSystem === Locale.MetricSystem;
        return `${now.toLocaleDateString(formatsLocale, Locale.LongFormat)} · ${now.toLocaleTimeString(formatsLocale, Locale.ShortFormat)} · `
            + `${Number(1234.56).toLocaleString(formatsLocale, "f", 2)} · ${metric ? "metric" : "imperial"}`;
    }
    // As the settings load (LanguageSettings.qml), and as the formats change.
    function apply() {
        writer.command = ["sh", "-c", 'mkdir -p "${1%/*}" && printf %s "$2" >"$1"', "sh", environment, Logic.environment(formats)];
        writer.running = true;
    }
    onFormatsChanged: apply()

    // systemd's environment.d, which the session's programs start with; its
    // folder may not be there yet.
    readonly property string environment: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/environment.d/formats.conf"
    Process {
        id: writer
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
        target: Settings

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
    Process {
        id: lister
        command: ["localectl", "list-locales"]
        stdout: StdioCollector {
            onStreamFinished: locales.installed = text.trim().split("\n").filter(l => l.endsWith(".UTF-8"))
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
