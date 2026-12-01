// A person's wallpaper, as their shell keeps it in
// /var/lib/wallpaper/USER/wallpaper.json, for what shows before they sign in,
// such as the login screen: what it shows now, `name`, which for an adaptive
// wallpaper is its picture for the season, the time of day, and the
// continent at the place kept there, looked at again each minute
// (adaptive.js); and the picture of their own, in the same folder. Without
// one, Four Seasons. It reads the files with XMLHttpRequest, which needs
// QML_XHR_ALLOW_FILE_READ=1 in the environment.
import QtQuick

Item {
    id: choice

    // The person, by user name.
    property string user
    readonly property string folder: user ? Presets.choices + "/" + user : ""
    // What to show, and how slowly it fades in (Backdrop.fade).
    property string name: Presets.standard
    property url picture
    property int fade: 400

    // What the person chose, where they are, and the pictures there are.
    property string chosen: Presets.standard
    property var place: null
    property var index: ({})

    function update(natural: bool) {
        const next = Presets.resolve(chosen, index, place, new Date());
        if (next !== name) {
            fade = natural ? 60000 : 400;
            name = next;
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
        picture = "";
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
                choice.picture = "file://" + asked + "/" + String(kept.image).split("/").pop();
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
