// The person's wallpaper, kept where the login screen reads it too:
// /var/lib/wallpaper/USER/wallpaper.json (SettingsFile.qml), in the folder
// that their sign-in makes theirs (choices/). Their own wallpapers are kept
// there as well, pictures and adaptive ones, with their index, mine.json,
// since their home is locked while they are signed out: added and removed
// by importing/wallpaper-import.
//
// An adaptive wallpaper shows the state that fits the season, the time of
// day, and the place where the computer is (adaptive.js): by its time zone,
// which is kept here too, for the login screen. It looks again each minute,
// and the next state fades in slowly.
//
// It also sets which text and icons the bars draw over it (Theme.lightEdges)
// from how light the shown file is along each edge, as the index has it,
// measured when the wallpaper was built or added, and whether it is light as
// a whole, which the automatic appearance follows (Theme.lightWallpaper).
// They change as the screens show the next one, not before.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.services
import Wallpaper as Backgrounds

Singleton {
    id: settings

    readonly property string folder: Backgrounds.Presets.choices + "/" + Quickshell.env("USER")
    // The choice: a wallpaper's name, such as "four-seasons", "pebbles", or
    // one's own, "mine/beach"; or one of an adaptive wallpaper's states kept,
    // such as "four-seasons/europe-winter-night".
    property alias wallpaper: adapter.wallpaper
    // What the screens are to show (Backdrop.file): the chosen wallpaper's
    // file, or of an adaptive one, its state now; how it comes in (Backdrop's
    // transition); and what of it stays in view.
    property string current: fileOf(wallpaper)
    property var transition: ({ style: "crossfade", seconds: 0.4, video: "" })
    readonly property var focusPoint: index.adaptive?.[adaptiveOf(wallpaper)]?.focus ?? [0.5, 0.5]
    // An adaptive wallpaper's layers, while it changes; not one state kept.
    readonly property var layers: index.adaptive?.[wallpaper]?.layers ?? []
    // What moves, by its poster's file (Backdrop's motions); and whether it
    // may now: not with motion reduced (Settings.reduceMotion), not while
    // locked, and not on a battery under 30%. A screen with a window in full
    // screen keeps its own still too (Wallpaper.qml).
    readonly property var motions: files("motion")
    readonly property bool reduced: Settings.reduceMotion
    readonly property bool motionAllowed: !reduced && !(Extensions.provided("lock")?.locked ?? false)
        && !(UPower.onBattery && (UPower.displayDevice?.percentage ?? 1) < 0.3)
    // Where the computer is, by its time zone: { latitude, longitude,
    // continent, area }, or null.
    property alias place: adapter.place
    // The file the screens show now (Backdrop.shown), or "" while the next
    // one loads.
    property string shown

    // The wallpapers there are, the system's and one's own (mine/…): the
    // adaptive ones, the one by default first, and the pictures.
    readonly property list<string> adaptiveNames: {
        const names = Object.keys(index.adaptive ?? {}).sort((a, b) => order(a) - order(b) || a.localeCompare(b));
        return names;
    }
    readonly property list<string> pictureNames: Object.keys(index.pictures ?? {})
        .sort((a, b) => order(a) - order(b) || a.localeCompare(b))

    // The system's first, the one by default before all, then one's own.
    function order(name: string): int {
        return name === Backgrounds.Presets.standard ? 0 : name.startsWith("mine/") ? 2 : 1;
    }

    // The adaptive wallpaper a choice is, or one of its states kept is; or "".
    function adaptiveOf(choice: string): string {
        if (index.adaptive?.[choice])
            return choice;
        const cut = choice.lastIndexOf("/");
        return cut > 0 && index.adaptive?.[choice.slice(0, cut)] ? choice.slice(0, cut) : "";
    }

    // What a choice shows now, as a file (Backdrop.file); the fallback for
    // one there is not.
    function fileOf(choice: string): string {
        return Backgrounds.Presets.resolve(choice, index, place, new Date()) || Backgrounds.Presets.fallback;
    }

    // A file's preview, small, for Settings' tiles.
    function previewOf(file: string): string {
        return previews[file] ?? file;
    }

    // ShapeBit's own wallpapers' titles, and their states' words, which
    // their manifests and file names hold in English, for the catalogs.
    readonly property var builtinTitles: [
        QT_TRANSLATE_NOOP("wallpaper", "Four Seasons"),
        QT_TRANSLATE_NOOP("wallpaper", "Valley"),
        QT_TRANSLATE_NOOP("wallpaper", "Pebbles"),
        QT_TRANSLATE_NOOP("wallpaper", "Ribbon"),
        QT_TRANSLATE_NOOP("wallpaper", "Africa"),
        QT_TRANSLATE_NOOP("wallpaper", "Asia"),
        QT_TRANSLATE_NOOP("wallpaper", "Australia"),
        QT_TRANSLATE_NOOP("wallpaper", "Desert"),
        QT_TRANSLATE_NOOP("wallpaper", "Europe"),
        QT_TRANSLATE_NOOP("wallpaper", "North"),
        QT_TRANSLATE_NOOP("wallpaper", "North America"),
        QT_TRANSLATE_NOOP("wallpaper", "South America"),
        QT_TRANSLATE_NOOP("wallpaper", "Tropics"),
        QT_TRANSLATE_NOOP("wallpaper", "Night"),
        QT_TRANSLATE_NOOP("wallpaper", "Twilight"),
        QT_TRANSLATE_NOOP("wallpaper", "Low Sun"),
        QT_TRANSLATE_NOOP("wallpaper", "High Sun"),
    ]

    // What a wallpaper is called in the person's language; a state, by its
    // name's words. One's own keep the titles they were given.
    function titleOf(name: string): string {
        const found = index.pictures?.[name] ?? index.adaptive?.[name];
        if (found?.mine)
            return found.title;
        return qsTranslate("wallpaper", found ? found.title : Backgrounds.Presets.title(name));
    }

    // Who made a wallpaper, and its license: one's own as its manifest says,
    // the system's, ours.
    function creditOf(name: string): string {
        const found = index.pictures?.[name] ?? index.adaptive?.[name];
        if (!found?.mine)
            return [found?.authors?.join(", "), Backgrounds.Presets.credit].filter(text => text).join(" · ");
        return [found.authors?.join(", "), found.license].filter(text => text).join(" · ");
    }

    // An adaptive wallpaper's states, each { id, when, file, preview }.
    function statesOf(name: string): var {
        return index.adaptive?.[name]?.states ?? [];
    }

    // Shows what the wallpaper is now: at once for a choice, slowly for a
    // change of light or season (`natural`).
    function update(natural: bool) {
        const next = fileOf(wallpaper);
        if (next !== current) {
            transition = Backgrounds.Presets.transition(index, wallpaper, current, next, natural);
            current = next;
        }
    }

    onWallpaperChanged: update(false)
    onIndexChanged: update(false)
    onPlaceChanged: update(false)
    Component.onCompleted: update(false)

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            settings.update(true);
            // The time zone may have changed, such as on a journey.
            zone.running = true;
        }
    }

    // The time zone, from /etc/localtime, which links to its file in
    // /usr/share/zoneinfo, and its place in the tables of zones: zone.tab,
    // which has every zone's, then zone1970.tab.
    Process {
        id: zone

        command: ["readlink", "/etc/localtime"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim().split("zoneinfo/")[1] ?? "";
                const found = name ? Backgrounds.Presets.placeOf(zones.text() + "\n" + newerZones.text(), name) : null;
                if (found && JSON.stringify(found) !== JSON.stringify(settings.place))
                    settings.place = found;
            }
        }
    }
    FileView {
        id: zones

        path: "/usr/share/zoneinfo/zone.tab"
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: newerZones

        path: "/usr/share/zoneinfo/zone1970.tab"
        blockLoading: true
        printErrors: false
    }

    // How light a file is along each edge, or null if not known.
    function luminancesOf(file: string): var {
        return edges[file] ?? null;
    }

    // Every wallpaper there is: the system's (backgrounds.json) and one's own
    // (mine.json), each read again when it changes; and each of their files'
    // edges and previews.
    property var system: ({})
    property var mine: ({})
    readonly property var index: Backgrounds.Presets.merged(system, mine)
    readonly property var edges: files("edges")
    readonly property var previews: files("preview")

    // { file: its key }, of every picture and state.
    function files(key: string): var {
        const found = {};
        for (const name in index.pictures ?? {})
            found[index.pictures[name].file] = index.pictures[name][key];
        for (const name in index.adaptive ?? {}) {
            for (const state of index.adaptive[name].states)
                found[state.file] = state[key];
        }
        return found;
    }

    component Index: FileView {
        id: indexFile

        property var parsed: ({})

        function read() {
            try {
                parsed = JSON.parse(text());
            } catch (e) {
                parsed = {};
            }
        }

        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: read()
        onLoadFailed: parsed = {}
        Component.onCompleted: read()
    }
    Index {
        path: Backgrounds.Presets.index
        onParsedChanged: settings.system = parsed
    }
    Index {
        path: settings.folder + "/mine.json"
        onParsedChanged: settings.mine = parsed
    }

    // Before a screen shows one, the one chosen.
    Binding {
        target: Theme
        property: "lightEdges"
        readonly property var luminances: settings.luminancesOf(settings.shown || settings.current)
        when: luminances !== null
        value: Backgrounds.Presets.lightEdges(luminances ?? {}, Theme.overLight, Theme.overDark)
        restoreMode: Binding.RestoreNone
    }
    Binding {
        target: Theme
        property: "lightWallpaper"
        readonly property var luminances: settings.luminancesOf(settings.shown || settings.current)
        when: luminances !== null
        value: Backgrounds.Presets.isLight(luminances ?? {})
        restoreMode: Binding.RestoreNone
    }

    // One's own: a picture, or a folder or .zip of an adaptive wallpaper,
    // added; and removed. Each says what came of it, by its name or what is
    // wrong: added(name), removed(name), refused(why).
    signal added(string name)
    signal removed(string name)
    signal refused(string why)
    readonly property bool busy: importer.running

    function add(path: string) {
        importer.run(["add", path]);
    }

    function remove(name: string) {
        importer.run(["remove", name.replace(/^mine\//, "")]);
    }

    // A picture of one's own, such as an application sets (the portal),
    // added and chosen.
    function useImage(path: string) {
        chooseAdded = true;
        add(path);
    }
    property bool chooseAdded

    Process {
        id: importer

        property string action

        function run(args: var) {
            action = args[0];
            command = ["/usr/libexec/desktop/wallpaper-import", settings.folder, ...args];
            running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                let result = {};
                try {
                    result = JSON.parse(text);
                } catch (e) {
                    result = { error: qsTr("Could not add it") };
                }
                if (result.error) {
                    settings.chooseAdded = false;
                    settings.refused(result.error);
                } else if (importer.action === "add") {
                    if (settings.chooseAdded)
                        settings.wallpaper = "mine/" + result.name;
                    settings.chooseAdded = false;
                    settings.added("mine/" + result.name);
                } else {
                    // One removed that was chosen gives way to the default.
                    const name = "mine/" + result.name;
                    if (settings.wallpaper === name || settings.wallpaper.startsWith(name + "/"))
                        settings.wallpaper = Backgrounds.Presets.standard;
                    settings.removed(name);
                }
            }
        }
    }

    SettingsFile {
        name: "wallpaper"
        directory: settings.folder
        // Earlier choices: a picture by its file, such as "pebbles.jpg", now
        // by its name; a gradient, since removed, the default; and a picture
        // of one's own, "Image", now one of one's own wallpapers (below).
        migrate: changes => {
            if (/\.(png|jpg)$/.test(changes.wallpaper ?? ""))
                changes.wallpaper = changes.wallpaper.replace(/\.(png|jpg)$/, "");
            if (["Slate", "Dune", "Fjord", "Moss"].includes(changes.wallpaper))
                delete changes.wallpaper;
            return changes;
        }

        // Each setting's type; its value by default is in the package's
        // defaults (defaults.json). Quickshell does not declare the
        // adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property string wallpaper
            // Where the computer is, for the login screen: { latitude,
            // longitude, continent, area }, or null.
            property var place
            // A picture of one's own as earlier shells kept it, which becomes
            // one of one's own wallpapers, once.
            property string image
        }

        onLoaded: {
            if (adapter.image) {
                settings.chooseAdded = settings.wallpaper === "Image";
                settings.add(settings.folder + "/" + adapter.image);
                adapter.image = "";
            } else if (settings.wallpaper === "Image") {
                settings.wallpaper = Backgrounds.Presets.standard;
            }
            // The settings of earlier shells, in ~/.config/desktop/wallpaper.json,
            // move here once: Dusk, since removed, as the default, and a picture
            // of one's own as one of one's own wallpapers.
            const earlier = (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/desktop/wallpaper.json";
            mover.command = ["sh", "-c", 'cat -- "$1" && rm -f -- "$1"', "sh", earlier];
            mover.running = true;
        }
    }

    Process {
        id: mover

        stdout: StdioCollector {
            onStreamFinished: {
                let earlier = {};
                try {
                    earlier = JSON.parse(text);
                } catch (e) {
                    return;
                }
                if (earlier.wallpaper === "Image" && earlier.image)
                    settings.useImage(earlier.image);
                else if (earlier.wallpaper && earlier.wallpaper !== "Dusk")
                    settings.wallpaper = earlier.wallpaper;
            }
        }
    }
}
