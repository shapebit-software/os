// The language's settings, kept in ~/.config/shapebit/language.json
// (SettingsFile.qml): the keyboard's (Keyboard.qml), the language and the formats
// (Locales.qml), each applied as they load.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.language

Singleton {
    // The keyboard layouts chosen, by code, such as ["us", "pl"]; empty keeps
    // the compositor's. "All windows", one layout for every window, or
    // "Each window". How long a key is held before it repeats, in
    // milliseconds, and how often it then repeats, a second. The key that
    // starts a special character (keyboard.js, specialKeys).
    property alias keyboards: adapter.keyboards
    property alias switching: adapter.switching
    property alias repeatDelay: adapter.repeatDelay
    property alias repeatRate: adapter.repeatRate
    property alias specialKey: adapter.specialKey
    // The person's language, a locale such as "bg_BG.UTF-8"; empty as the
    // system's.
    property alias language: adapter.language
    // How dates, times, numbers, money, and measures read, by a locale such
    // as "pl_PL.UTF-8"; empty as the person's language.
    property alias formats: adapter.formats

    SettingsFile {
        name: "language"
        legacy: "settings"
        onLoaded: {
            Keyboard.apply();
            Locales.apply();
        }

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property list<string> keyboards
            property string switching
            property int repeatDelay
            property int repeatRate
            property string specialKey
            property string language
            property string formats
        }
    }
}
