// A person's wallpaper, as their shell keeps it in
// /var/lib/shapebit/wallpaper/USER/wallpaper.json, for what shows before they sign in,
// such as the login screen: the file it shows now (Backdrop.file), which for
// an adaptive wallpaper is its state for the season, the time of day, and
// the place kept there, looked at again each minute (adaptive.js); their own
// wallpapers too, in the same folder (mine.json). Without one, Four Seasons.
// It reads the files with XMLHttpRequest, which needs
// QML_XHR_ALLOW_FILE_READ=1 in the environment.
import QtQuick

Item {
    id: choice

    // The person, by user name.
    property string user
    readonly property string folder: user ? Presets.choices + "/" + user : ""
    // What to show, how slowly it fades in, and what of it stays in view
    // (Backdrop's file, transition, and focusPoint).
    property string file: Presets.fallback
    property var transition: ({ style: "crossfade", seconds: 0.4, video: "" })
    readonly property var focusPoint: index.adaptive?.[chosen.split("/")[0]]?.focus ?? [0.5, 0.5]
    // An adaptive wallpaper's layers, while it changes (Backdrop's layers),
    // and what moves, by its poster's file (Backdrop's motions).
    readonly property var layers: index.adaptive?.[chosen]?.layers ?? []
    readonly property var motions: {
        const found = {};
        for (const name in index.adaptive ?? {}) {
            for (const state of index.adaptive[name].states) {
                if (state.motion)
                    found[state.file] = state.motion;
            }
        }
        return found;
    }

    // What the person chose, where they are, and the pictures there are.
    property string chosen: Presets.standard
    property var place: null
    property var index: ({})
    // The system's wallpapers, and the person's own (mine.json).
    property var system: ({})
    property var mine: ({})

    function update(natural: bool) {
        const next = Presets.resolve(chosen, index, place, new Date()) || Presets.fallback;
        if (next !== file) {
            transition = Presets.transition(index, chosen, file, next, natural);
            file = next;
        }
    }

    function get(path: string, done: var) {
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE)
                return;
            try {
                done(JSON.parse(request.responseText));
            } catch (e) {
                // No file, or not one of a shell's: as it was.
            }
        };
        request.open("GET", "file://" + path);
        request.send();
    }

    function read() {
        chosen = Presets.standard;
        mine = {};
        index = Presets.merged(system, mine);
        place = null;
        update(false);
        if (!folder)
            return;
        const asked = folder;
        get(folder + "/wallpaper.json", kept => {
            if (asked !== choice.folder)
                return;
            choice.place = typeof kept.place?.latitude === "number" ? kept.place : null;
            if (kept.wallpaper)
                choice.chosen = kept.wallpaper;
            choice.update(false);
        });
        get(folder + "/mine.json", found => {
            if (asked !== choice.folder)
                return;
            choice.mine = found;
            choice.index = Presets.merged(choice.system, found);
            choice.update(false);
        });
    }

    onFolderChanged: read()
    Component.onCompleted: {
        get(Presets.index, found => {
            choice.system = found;
            choice.index = Presets.merged(found, choice.mine);
            choice.update(false);
        });
        read();
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: choice.update(true)
    }
}
