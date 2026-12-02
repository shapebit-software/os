// The system's language, such as "en_GB.UTF-8", and those installed, which
// Settings > Language & Region changes through localectl, asking for an
// administrator; read again whenever Settings opens.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: locales

    property string system
    property list<string> installed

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
