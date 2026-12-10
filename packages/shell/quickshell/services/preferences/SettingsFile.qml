import QtQuick
import Quickshell
import Quickshell.Io
import "store.js" as Store

// Settings of the shell (Settings.qml) or of an extension, by NAME, the
// extension's own and no other's: the defaults beside its QML, in the
// shell's NAME/defaults.json (the shell's, its defaults.json), with the
// person's changes over them, kept in ~/.config/shapebit/NAME.json or another
// directory (store.js). Its child, a JsonAdapter, holds what applies, each setting a
// property of its type. A change to the adapter saves only what differs from
// the defaults: the file is made with the first change and goes when nothing
// differs. Edits to the file take effect at once.
QtObject {
    id: file

    // The file's name, without .json: "shell" for the shell's, or the
    // extension's name. Two of one name would overwrite each other, so the
    // second says so in the journal and keeps nothing (store.js, claim).
    required property string name
    // Where its defaults are: beside the extension's QML.
    property string defaultsPath: Quickshell.shellDir + "/" + name + "/defaults.json"
    // A file of an earlier name, read once when NAME.json is not there yet.
    property string legacy
    // Brings changes of an older shape up to date: (changes) => changes.
    property var migrate: null
    // The settings that apply.
    default property QtObject adapter

    // The folder of the person's settings; another for settings that more
    // than the shell reads, such as the wallpaper, which the login screen does.
    property string directory: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/shapebit"
    readonly property string path: directory + "/" + name + ".json"
    // What the package sets, and what the person changed of it.
    property var defaults: ({})
    property var changes: ({})
    property bool ready
    property bool applying

    // Once the settings apply, at the start.
    signal loaded

    // Whether the person changed a setting.
    function changed(key: string): bool {
        return Object.keys(changes).includes(key);
    }

    // Sets the settings named, or all, back to their defaults.
    function reset(keys: var) {
        const names = keys ?? Object.keys(changes);
        for (const key of names) {
            if (defaults[key] !== undefined)
                adapter[key] = Store.copy(defaults[key]);
        }
    }

    // Sets the adapter to the defaults with these changes over them, each
    // setting only if it differs; a key the adapter does not declare is
    // left out.
    function apply(next: var) {
        const values = Store.merge(defaults, next);
        const declared = Store.snapshot(adapter);
        applying = true;
        for (const key of Object.keys(declared)) {
            if (values[key] !== undefined && !Store.same(declared[key], values[key]))
                adapter[key] = values[key];
        }
        applying = false;
        changes = Store.diff(Store.snapshot(adapter), defaults);
    }

    // Keeps what differs from the defaults, or takes the file away when
    // nothing does.
    function save() {
        if (applying || !ready)
            return;
        const next = Store.diff(Store.snapshot(adapter), defaults);
        if (Store.same(next, changes))
            return;
        changes = next;
        if (Object.keys(next).length)
            changesFile.setText(JSON.stringify(next, null, 2) + "\n");
        else
            Quickshell.execDetached(["rm", "-f", path]);
    }

    readonly property FileView defaultsFile: FileView {
        path: file.defaultsPath
        blockLoading: true
        printErrors: false
    }
    readonly property FileView legacyFile: FileView {
        path: file.legacy ? file.directory + "/" + file.legacy + ".json" : ""
        blockLoading: true
        printErrors: false
    }
    readonly property FileView changesFile: FileView {
        path: file.path
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: if (file.ready)
            file.apply(Store.parse(text()))
        onLoadFailed: if (file.ready)
            file.apply({})
    }

    property bool owner

    Component.onDestruction: {
        if (owner)
            Store.release(name);
    }

    Component.onCompleted: {
        owner = Store.claim(name);
        if (!owner) {
            console.warn(`Extensions: settings "${name}" are another's: kept nothing`);
            return;
        }
        // The first save needs the directory.
        Quickshell.execDetached(["mkdir", "-p", directory]);
        // What the adapter declares, with the package's defaults over it.
        defaults = Store.merge(Store.snapshot(adapter), Store.parse(defaultsFile.text()));
        let next = Store.parse(changesFile.text());
        let moved = false;
        if (!Object.keys(next).length && legacy) {
            next = Store.parse(legacyFile.text());
            moved = Object.keys(next).length > 0;
        }
        if (migrate) {
            const current = migrate(Store.copy(next));
            moved = moved || !Store.same(current, next);
            next = current;
        }
        apply(next);
        // A JsonAdapter says when a setting changes; QtObject does not declare it.
        adapter.adapterUpdated.connect(save); // qmllint disable missing-property
        ready = true;
        // An old file's settings go into this one, as only what differs.
        if (moved) {
            changes = {};
            save();
        }
        loaded();
    }
}
