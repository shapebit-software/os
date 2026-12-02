// A person's wallpaper, as their shell keeps it in
// /var/lib/wallpaper/USER/wallpaper.json, for what shows before they sign in,
// such as the login screen: the file it shows now (Backdrop.file), which for
// an adaptive wallpaper is its state for the season, the time of day, and
// the place kept there, looked at again each minute (adaptive.js), or the
// picture of their own, in the same folder. Without one, Four Seasons. It
// reads the files with XMLHttpRequest, which needs QML_XHR_ALLOW_FILE_READ=1
// in the environment.
import QtQuick

Item {
    id: choice

    // The person, by user name.
    property string user
    readonly property string folder: user ? Presets.choices + "/" + user : ""
    // What to show, how slowly it fades in, and what of it stays in view
    // (Backdrop's file, fade, and focusPoint).
    property string file: Presets.fallback
    property int fade: 400
    readonly property var focusPoint: index.adaptive?.[chosen.split("/")[0]]?.focus ?? [0.5, 0.5]
    // The picture of the person's own, by its path from /.
    property string own

    // What the person chose, where they are, and the pictures there are.
    property string chosen: Presets.standard
    property var place: null
    property var index: ({})

    function update(natural: bool) {
        const next = chosen === "Image" && own ? own : Presets.resolve(chosen, index, place, new Date()) || Presets.fallback;
        if (next !== file) {
            fade = natural ? 60000 : 400;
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
        own = "";
        place = null;
        update(false);
        if (!folder)
            return;
        const asked = folder;
        get(folder + "/wallpaper.json", kept => {
            if (asked !== choice.folder)
                return;
            // Only a file in the folder.
            if (kept.image)
                choice.own = asked + "/" + String(kept.image).split("/").pop();
            choice.place = typeof kept.place?.latitude === "number" ? kept.place : null;
            if (kept.wallpaper)
                choice.chosen = kept.wallpaper;
            choice.update(false);
        });
    }

    onFolderChanged: read()
    Component.onCompleted: {
        get(Presets.index, found => {
            choice.index = found;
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
