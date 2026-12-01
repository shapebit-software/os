// The person's wallpaper, kept where the login screen reads it too:
// /var/lib/wallpaper/USER/wallpaper.json (SettingsFile.qml), in the folder
// that their sign-in makes theirs (choices/). A picture of their own is
// copied there, since their home is locked while they are signed out.
//
// An adaptive wallpaper shows the picture that fits the season, the time of
// day, and the continent where the computer is (adaptive.js): by its time
// zone's place, which is kept here too, for the login screen. It looks again each minute, and the
// next picture fades in slowly.
//
// It also sets which text and icons the bars draw over it (Theme.lightEdges)
// from how light the shown wallpaper is along each edge: the package's
// pictures as measured when it was built (backgrounds.json), a gradient by
// its colors, and a picture of one's own as measured once, when chosen, and
// kept here. They change as the screens show the next wallpaper, not before.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import Wallpaper as Backgrounds

Singleton {
    id: settings

    // The presets (Presets.qml): the one by default first, the adaptive
    // wallpapers, the pictures there are, then the gradients.
    readonly property list<string> presets: {
        const standard = Backgrounds.Presets.standard;
        const pictures = Object.keys(shipped).filter(name => !name.includes("/")).sort();
        const all = [...Object.keys(adaptive).sort(), ...pictures, ...Object.keys(Backgrounds.Presets.gradients)];
        return all.includes(standard) ? [standard, ...all.filter(name => name !== standard)] : all;
    }
    // The adaptive wallpapers: { name: [its pictures' file names] }.
    readonly property var adaptive: Backgrounds.Presets.adaptive(shipped)
    readonly property string folder: Backgrounds.Presets.choices + "/" + Quickshell.env("USER")
    property alias wallpaper: adapter.wallpaper
    // The picture of one's own, for "Image": its file in the folder.
    property alias image: adapter.image
    readonly property url picture: image ? "file://" + folder + "/" + image : ""
    // What the screens are to show: the wallpaper chosen, or of an adaptive
    // one, its picture now; and how slowly it fades in.
    property string current: wallpaper
    property int fade: 400
    // Where the computer is, by its time zone: { latitude, longitude,
    // continent }, or null.
    property alias place: adapter.place
    // The wallpaper the screens show now (Backdrop.shown), or "" while the
    // next one loads.
    property string shown
    // A picture of one's own not measured yet (Tone.qml, in Wallpaper.qml).
    readonly property bool unmeasured: wallpaper === "Image" && image !== "" && !luminancesOf("Image")

    // What an adaptive wallpaper, or any other, shows now.
    function resolve(name: string): string {
        return Backgrounds.Presets.resolve(name, shipped, place, new Date());
    }

    // Shows what the wallpaper is now: at once for a choice, slowly for a
    // change of light or season (`natural`).
    function update(natural: bool) {
        const next = resolve(wallpaper);
        if (next !== current) {
            fade = natural ? 60000 : 400;
            current = next;
        }
    }

    onWallpaperChanged: update(false)
    onShippedChanged: update(false)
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

    // How light a wallpaper is along each edge, by its name, or null if not
    // known.
    function luminancesOf(name: string): var {
        if (Backgrounds.Presets.gradients[name])
            return Backgrounds.Presets.gradientLuminances(name);
        if (name === "Image")
            return adapter.imageTone?.image === image ? adapter.imageTone.edges : null;
        return shipped[name] ?? null;
    }

    // Keeps what a picture of one's own measures, if it is still the one.
    function keepTone(source: string, luminances: var) {
        if (source === picture.toString())
            adapter.imageTone = { image: image, edges: luminances };
    }

    // Every picture there is (backgrounds.json), read again when an update
    // changes it.
    property var shipped: ({})
    FileView {
        id: measuredFile

        function read() {
            try {
                settings.shipped = JSON.parse(text());
            } catch (e) {
                settings.shipped = {};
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
        // The pictures were PNGs; the system has them as JPEGs.
        migrate: changes => {
            if (/\.png$/.test(changes.wallpaper ?? ""))
                changes.wallpaper = changes.wallpaper.replace(/\.png$/, ".jpg");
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
