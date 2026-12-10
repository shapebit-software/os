// How the time and dates read, by the person's formats (Locales.qml) and
// the settings kept in ~/.config/shapebit/clock.json (SettingsFile.qml): on the bar, the lock screen, and elsewhere; and the
// system's time zone and whether it sets the time from the network, which
// Settings > Language & Region changes through timedatectl, asking for an administrator.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.language
import "clock.js" as Clock

Singleton {
    id: time

    // "12-hour" or "24-hour".
    property alias timeFormat: adapter.timeFormat
    // How dates read, by the formats: "US", "UK", or "EU" (clock.js).
    readonly property string regionShown: Clock.regionOf(Locales.formatsName, Locales.formatsLocale.dateFormat(Locale.ShortFormat))
    // A date in a pattern, with the formats' names of days and months.
    function formatDate(date: date, pattern: string): string {
        return date.toLocaleDateString(Locales.formatsLocale, pattern);
    }
    readonly property string timePattern: Clock.timePattern(timeFormat, false)
    // What the clock on a bar shows: the weekday, the date, and the seconds,
    // its options in Settings > Bars.
    property alias weekday: adapter.weekday
    property alias date: adapter.date
    property alias seconds: adapter.seconds
    readonly property string barDatePattern: Clock.datePattern(regionShown, weekday, date)
    readonly property string barTimePattern: Clock.timePattern(timeFormat, seconds)
    readonly property string datePattern: ({ "US": "ddd MMM d", "UK": "ddd d MMM", "EU": "ddd d.M." })[regionShown]
    readonly property string longDatePattern: ({ "US": "dddd, MMMM d", "UK": "dddd d MMMM", "EU": "dddd, d. MMMM" })[regionShown]

    // The system's time zone, those there are, and whether the time comes
    // from the network; read again whenever Settings opens.
    property string zone
    property list<string> zones
    property bool automatic

    // Changes the time settings through timedatectl; then reads them again.
    function set(args: list<string>) {
        setter.command = ["timedatectl", ...args];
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
            if (!time.zones.length)
                lister.running = true;
        }
    }

    // timedatectl show prints "Timezone=Europe/Warsaw" and "NTP=yes".
    Process {
        id: reader
        command: ["timedatectl", "show", "--property=Timezone", "--property=NTP"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = name => (text.match(new RegExp(`^${name}=(.*)$`, "m")) ?? [])[1] ?? "";
                time.zone = value("Timezone");
                time.automatic = value("NTP") === "yes";
            }
        }
    }
    Process {
        id: lister
        command: ["timedatectl", "list-timezones"]
        stdout: StdioCollector {
            onStreamFinished: time.zones = text.trim().split("\n")
        }
    }
    Process {
        id: setter
        onRunningChanged: {
            if (!running)
                reader.running = true;
        }
    }

    SettingsFile {
        name: "clock"
        legacy: "settings"

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string timeFormat
            property bool weekday
            property bool date
            property bool seconds
        }
    }
}
