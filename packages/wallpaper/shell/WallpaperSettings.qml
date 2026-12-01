// The person's wallpaper, kept where the login screen reads it too:
// /var/lib/wallpaper/USER/wallpaper.json (SettingsFile.qml), in the folder
// that their sign-in makes theirs (choices/). A picture of their own is
// copied there, since their home is locked while they are signed out.
//
// An adaptive wallpaper shows the state that fits the season, the time of
// day, and the place where the computer is (adaptive.js): by its time zone,
// which is kept here too, for the login screen. It looks again each minute,
// and the next state fades in slowly.
//
// It also sets which text and icons the bars draw over it (Theme.lightEdges)
// from how light the shown file is along each edge: the index's, as measured
// when the package was built (backgrounds.json), and a picture of one's own
// as measured once, when chosen, and kept here. They change as the screens
// show the next one, not before.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import Wallpaper as Backgrounds

Singleton {
    id: settings

    // The wallpapers there are (Presets.qml), the one by default first, the
    // adaptive ones, then the pictures.
    readonly property list<string> presets: {
        const standard = Backgrounds.Presets.standard;
        const all = [...Object.keys(index.adaptive ?? {}).sort(), ...Object.keys(index.pictures ?? {}).sort()];
        return all.includes(standard) ? [standard, ...all.filter(name => name !== standard)] : all;
    }
    readonly property string folder: Backgrounds.Presets.choices + "/" + Quickshell.env("USER")
    // The choice: a wallpaper's name, such as "four-seasons" or "pebbles", one
    // of an adaptive wallpaper's states kept, such as
    // "four-seasons/europe-winter-night", or "Image", a picture of one's own.
    property alias wallpaper: adapter.wallpaper
    // The picture of one's own, for "Image": its file in the folder, and its
    // path from /.
    property alias image: adapter.image
    readonly property string own: image ? folder + "/" + image : ""
    // What the screens are to show (Backdrop.file): the chosen wallpaper's
    // file, or of an adaptive one, its state now; how slowly it fades in; and
    // what of it stays in view.
    property string current: fileOf(wallpaper)
    property int fade: 400
    readonly property var focusPoint: index.adaptive?.[wallpaper.split("/")[0]]?.focus ?? [0.5, 0.5]
    // Where the computer is, by its time zone: { latitude, longitude,
    // continent }, or null.
    property alias place: adapter.place
    // The file the screens show now (Backdrop.shown), or "" while the next
    // one loads.
    property string shown
    // A picture of one's own not measured yet (Tone.qml, in Wallpaper.qml).
    readonly property bool unmeasured: wallpaper === "Image" && image !== "" && !luminancesOf(own)

    // What a choice shows now, as a file (Backdrop.file): a picture of one's
    // own by its path, or the index's; the fallback for one there is not.
    function fileOf(choice: string): string {
        if (choice === "Image")
            return own || Backgrounds.Presets.fallback;
        return Backgrounds.Presets.resolve(choice, index, place, new Date()) || Backgrounds.Presets.fallback;
    }

    // A file's preview, small, for Settings' tiles: the index's, or a picture
    // of one's own as it is.
    function previewOf(file: string): string {
        return file.startsWith("/") ? file : "previews/" + file;
    }

    // What a wallpaper is called: the index's title, or by its name.
    function titleOf(name: string): string {
        if (name === "Image")
            return qsTr("Your own picture");
        const parts = name.split("/");
        const wallpaper = index.adaptive?.[parts[0]];
        if (wallpaper && parts.length === 1)
            return wallpaper.title;
        return index.pictures?.[name]?.title ?? Backgrounds.Presets.title(name);
    }

    // An adaptive wallpaper's states, each { id, when, file, preview }, or
    // none for another.
    function statesOf(name: string): var {
        return index.adaptive?.[name]?.states ?? [];
    }

    // Shows what the wallpaper is now: at once for a choice, slowly for a
    // change of light or season (`natural`).
    function update(natural: bool) {
        const next = fileOf(wallpaper);
        if (next !== current) {
            fade = natural ? 60000 : 400;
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

    // How light a file is along each edge, or null if not known: the
    // index's, measured when it was built, or a picture of one's own, as
    // measured once.
    function luminancesOf(file: string): var {
        if (file && file === own)
            return adapter.imageTone?.image === image ? adapter.imageTone.edges : null;
        return edges[file] ?? null;
    }

    // Keeps what a picture of one's own measures, if it is still the one.
    function keepTone(source: string, luminances: var) {
        if (source === Backgrounds.Presets.url(own).toString())
            adapter.imageTone = { image: image, edges: luminances };
    }

    // Every wallpaper there is (backgrounds.json), read again when an update
    // changes it; and each of its files' edges.
    property var index: ({})
    readonly property var edges: {
        const found = {};
        for (const name in index.pictures ?? {})
            found[index.pictures[name].file] = index.pictures[name].edges;
        for (const name in index.adaptive ?? {}) {
            for (const state of index.adaptive[name].states)
                found[state.file] = state.edges;
        }
        return found;
    }
    FileView {
        id: indexFile

        function read() {
            try {
                settings.index = JSON.parse(text());
            } catch (e) {
                settings.index = {};
            }
        }

        path: Backgrounds.Presets.index
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: read()
        Component.onCompleted: read()
    }
    // Before a screen shows one, the one chosen.
    Binding {
        target: Theme
        property: "lightEdges"
        readonly property var luminances: settings.luminancesOf(settings.shown || settings.current)
        when: luminances !== null
        value: Backgrounds.Presets.lightEdges(luminances ?? {})
        restoreMode: Binding.RestoreNone
    }

    // A copy of a picture of the person's own becomes the wallpaper, in place
    // of the one before.
    function useImage(path: string) {
        const name = "picture-" + Date.now();
        copy.command = ["sh", "-c", 'cp -- "$2" "$1/$3.part" && mv -- "$1/$3.part" "$1/$3" '
            + '&& find "$1" -maxdepth 1 -name "picture-*" ! -name "$3" -delete && echo "$3"', "sh", folder, path, name];
        copy.running = true;
    }

    // It prints the copy's name once it is kept.
    Process {
        id: copy

        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (!name.startsWith("picture-")) {
                    console.warn(`Wallpaper: could not keep the picture in ${settings.folder}`);
                    return;
                }
                settings.image = name;
                settings.wallpaper = "Image";
            }
        }
    }


    SettingsFile {
        name: "wallpaper"
        directory: settings.folder
        // Earlier choices: a picture by its file, such as "pebbles.jpg", now
        // by its name, and a gradient, since removed, the default.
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
            property string image
            // What a picture of one's own measures: { image, edges }.
            property var imageTone
            // Where the computer is, for the login screen: { latitude,
            // longitude, continent }, or null.
            property var place
        }

        // The settings of earlier shells, in ~/.config/desktop/wallpaper.json,
        // move here once: Dusk, since removed, as the default, and a picture of
        // one's own as its copy.
        onLoaded: {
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
