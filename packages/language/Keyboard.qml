// The keyboard layouts of the session and the active one, from the
// compositor, which has them from the person's choice (Settings > Keyboard >
// Keyboards), and the keyboard's settings: how keys repeat, the key for
// special characters, and whether each window keeps its own layout (keyboard.js);
// kept with the language's settings (LanguageSettings.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import "keyboard.js" as Logic

Singleton {
    id: keyboard

    // Layout codes, such as "us" or "de".
    property list<string> layouts
    // The layouts chosen, by code, such as ["us", "pl"]; empty keeps the
    // compositor's.
    readonly property list<string> keyboards: LanguageSettings.keyboards
    readonly property list<string> chosen: keyboards.length ? keyboards : layouts
    // "All windows", one layout for every window, or "Each window", which
    // keeps the one each window had, the first for a new one.
    readonly property string switching: LanguageSettings.switching
    // How long a key is held before it repeats, in milliseconds, and how
    // often it then repeats, a second.
    readonly property int repeatDelay: LanguageSettings.repeatDelay
    readonly property int repeatRate: LanguageSettings.repeatRate
    // The key that starts a special character (Logic.specialKeys).
    readonly property string specialKey: LanguageSettings.specialKey
    readonly property var specialKeys: Object.keys(Logic.specialKeys)
    readonly property var delays: Logic.delays
    readonly property var rates: Logic.rates
    function between(range: var, at: real): int {
        return Logic.between(range, at);
    }
    function along(range: var, value: real): real {
        return Logic.along(range, value);
    }
    readonly property string config: Logic.config({ repeatDelay: repeatDelay, repeatRate: repeatRate, specialKey: specialKey })
    onConfigChanged: Compositor.dispatch(config)

    // Each window's layout, by its address, and the window in use.
    property var memory: ({})
    property string window
    onActiveChanged: {
        if (switching === "Each window")
            memory = Logic.remember(memory, window, active);
    }
    onSwitchingChanged: memory = ({})

    onKeyboardsChanged: {
        if (keyboards.length) {
            Compositor.setKeyboards(keyboards);
            refresh();
        }
    }
    property int active
    // The active layout's language, such as "EN" for "us", as the bar shows it.
    readonly property string code: active < layouts.length ? languageOf(layouts[active]) : ""
    // Layout names and languages by code, such as "English (US)" and "en",
    // from the xkb rules.
    property var names: ({})
    property var languages: ({})

    function nameOf(layout: string): string {
        return names[layout] ?? layout;
    }

    function languageOf(layout: string): string {
        return (languages[layout] ?? layout).toUpperCase();
    }

    // How the letter keys are arranged, for the layouts of Latin script.
    function arrangementOf(layout: string): string {
        if (["de", "at", "ch", "cz", "sk", "hu", "si", "hr", "ba"].includes(layout))
            return "QWERTZ";
        if (["fr", "be"].includes(layout))
            return "AZERTY";
        if (["ru", "ua", "by", "bg", "mk", "gr", "il", "ara", "ir", "jp", "kr", "cn", "th", "in", "am", "ge"].includes(layout))
            return "";
        return "QWERTY";
    }

    // Reads the layouts again, after Settings changed them.
    function refresh() {
        devices.running = true;
    }

    function select(index: int) {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", String(index)]);
    }

    Process {
        id: devices

        command: ["hyprctl", "devices", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const keyboards = JSON.parse(text).keyboards;
                const main = keyboards.find(k => k.main) ?? keyboards[0];
                if (!main)
                    return;
                keyboard.layouts = main.layout.split(",");
                keyboard.active = main.active_layout_index;
            }
        }
    }

    // The compositor reports layout switches and configuration reloads.
    Connections {
        target: Hyprland

        function onRawEvent(event: HyprlandEvent) {
            if (event.name === "activelayout" || event.name === "configreloaded")
                devices.running = true;
            if (event.name === "activewindowv2") {
                keyboard.window = event.data;
                const wanted = Logic.layoutOf(keyboard.memory, event.data);
                if (keyboard.switching === "Each window" && event.data && wanted !== keyboard.active && wanted < keyboard.layouts.length)
                    keyboard.select(wanted);
            }
            if (event.name === "closewindow")
                keyboard.memory = Logic.remember(keyboard.memory, event.data, -1);
        }
    }

    FileView {
        path: "/usr/share/X11/xkb/rules/evdev.xml"
        onLoaded: {
            // Each layout: <layout><configItem><name>, maybe a comment,
            // <shortDescription> (the language), and <description>.
            const pattern = /<layout>\s*<configItem>\s*<name>([^<]+)<\/name>\s*(?:<!--.*?-->\s*)?<shortDescription>([^<]+)<\/shortDescription>\s*<description>([^<]+)<\/description>/g;
            const names = {}, languages = {};
            const xml = text();
            for (let match = pattern.exec(xml); match; match = pattern.exec(xml)) {
                names[match[1]] = match[3];
                languages[match[1]] = match[2];
            }
            keyboard.names = names;
            keyboard.languages = languages;
        }
    }

    // As the settings load (LanguageSettings.qml).
    function apply() {
        if (keyboards.length)
            Compositor.setKeyboards(keyboards);
        Compositor.dispatch(config);
    }
}
