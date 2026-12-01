pragma Singleton

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import "extensions.js" as Merge
import qs.services

// The extensions that the shell shows: each NAME.qml in extensions/ of the
// shell's folder, an Extension, which the extension's package installs. The shell
// merges what they add with its own (extensions.js).
Singleton {
    id: root

    // The version of what an extension adds (Extension.qml): 2 has items'
    // places.
    readonly property int api: 2
    // The extensions, loaded.
    property list<QtObject> list
    readonly property var pageComponents: Merge.pageComponents(list)
    readonly property var shortcuts: Merge.shortcuts(list, warn)
    readonly property var surfaces: [].concat(...list.map(f => Array.from(f.surfaces)))
    readonly property var items: Merge.items(list, warn)
    // The panels, each made for every screen (Panels.qml): the items', and
    // those no item opens.
    readonly property var panels: Object.values(items).map(i => i.panel).filter(p => p)
        .concat(...list.map(f => Array.from(f.panels)))
        .filter((panel, i, all) => all.indexOf(panel) === i)
    // What the shell needs an extension to provide.
    readonly property list<string> required: ["lock", "settings-entry"]
    readonly property var portals: Merge.portals(list)
    // What extensions are doing now (Extension.activity).
    readonly property var activity: Merge.activity(list)
    // Whether an extension holds banners back.
    readonly property bool quiet: list.some(f => f.quiet)

    // The first thing an extension is doing of a kind, such as "recording",
    // or null.
    function doing(kind: string): var {
        return activity.find(a => a.kind === kind) ?? null;
    }

    // What an extension does for others (Extension.provides), or null.
    function provided(name) {
        return Merge.provided(list, name, warn);
    }

    // Settings shows a page of an extension's, such as from a row of its section,
    // or a section.
    signal pageAsked(string id)
    signal sectionAsked(string id)

    function openPage(id) {
        pageAsked(id);
    }

    function openSection(id) {
        sectionAsked(id);
    }

    // A click on a bar off any of its buttons, which extensions hear.
    function clickedOff() {
        for (const extension of list) {
            try {
                extension.clickedOff();
            } catch (error) {
                warn(`${extension.name}: clickedOff: ${error}`);
            }
        }
    }

    // What went wrong in an extension, said in the journal, where openQA's
    // check of the shell reads it: "NAME: what: error".
    function warn(problem: string) {
        console.warn(`Extensions: ${problem}`);
    }

    function sections(own) {
        return Merge.sections(own, list);
    }

    function welcome(own) {
        return Merge.welcome(own, list);
    }

    function groups(own) {
        return Merge.groups(own, list);
    }

    // What is wrong in what the extensions add, beside the shell's own Settings
    // (extensions.js), said once in the journal, as openQA's check of the shell
    // reads, when both the extensions and Settings are there: Settings gives
    // its own, { sections, groups, pages }, on every screen.
    property var own: null
    property bool checked

    function check(settings) {
        own = settings;
        report();
    }

    function report() {
        if (checked || !own || folder.status !== FolderListModel.Ready)
            return;
        checked = true;
        for (const problem of Merge.problems(Object.assign({ required: required }, own), list))
            console.warn(`Extensions: ${problem}`);
    }

    function pages(own) {
        return Merge.pages(own, list);
    }

    function pageRows(own) {
        return Merge.pageRows(own, list);
    }

    // Safe mode, which systemd starts after the shell failed again and again
    // (shell-safe.service): only the extensions the shell needs load.
    readonly property bool safe: Quickshell.env("SHELL_SAFE_MODE") === "1"
    // Every extension there is, by name: the folder's files.
    property list<string> available
    // Those the shell needs, which cannot be turned off and alone load in
    // safe mode (the shell's defaults, Settings.essential).
    readonly property list<string> essential: Settings.essential
    // Those the person turned off (extensions.json).
    readonly property list<string> off: store.off
    // The person's own extensions that are on, by id, and what each was
    // given, its permissions by name, which extension-host reads.
    readonly property list<string> on: store.on
    readonly property var granted: store.granted

    // Turns one of the person's own on, giving it what it asks for, or off.
    function setUserExtension(id: string, on: bool, permissions: var) {
        if (on) {
            store.granted = Object.assign({}, store.granted, { [id]: permissions });
            store.on = [...store.on.filter(i => i !== id), id];
        } else {
            store.on = store.on.filter(i => i !== id);
        }
    }

    // Whether an extension loads: not turned off, and in safe mode, needed.
    function loads(name: string): bool {
        return Merge.loads(name, essential, off, safe);
    }

    // Turns an extension on or off; those the shell needs stay on.
    function setOn(name: string, on: bool) {
        if (essential.includes(name))
            return;
        store.off = on ? store.off.filter(n => n !== name) : [...store.off.filter(n => n !== name), name];
    }

    // Loads the extensions that the folder lists and that load, once it has
    // read them, and again as they are turned on and off. One that fails to
    // load, is written for another API, or names itself apart from its file
    // says why in the journal, and the others still load.
    function load() {
        if (folder.status !== FolderListModel.Ready)
            return;
        const names = [];
        const loaded = [];
        for (let i = 0; i < folder.count; i++) {
            const url = folder.get(i, "fileUrl");
            const name = String(folder.get(i, "fileBaseName"));
            names.push(name);
            if (!loads(name))
                continue;
            const component = Qt.createComponent(url);
            const extension = component.status === Component.Ready ? component.createObject(root) as Extension : null;
            if (!extension) {
                console.warn(`Extensions: ${url}: ${component.errorString()}`);
            } else if (extension.api !== api) {
                console.warn(`Extensions: ${extension.name}: written for API ${extension.api}, the shell's is ${api}`);
                extension.destroy();
            } else if (extension.name !== name) {
                console.warn(`Extensions: ${name}: names itself "${extension.name}"`);
                extension.destroy();
            } else {
                loaded.push(extension);
            }
        }
        const old = Array.from(list);
        available = names;
        list = loaded;
        for (const extension of old)
            extension.destroy();
        report();
    }

    onOffChanged: load()

    // Which extensions the person turned off, and which of their own are on
    // and what each was given, kept in ~/.config/desktop/extensions.json
    // (desktop-extensions and extension-host change it too).
    SettingsFile {
        id: store

        property alias off: adapter.off
        property alias on: adapter.on
        property alias granted: adapter.granted

        name: "extensions"

        // Quickshell does not declare the adapter's type to tooling.
        JsonAdapter { // qmllint disable unresolved-type
            id: adapter

            property list<string> off: []
            property list<string> on: []
            property var granted: ({})
        }
    }

    FolderListModel {
        id: folder

        // The shell's folder's, wherever this file is in it.
        folder: "file://" + Quickshell.shellDir + "/extensions"
        nameFilters: ["*.qml"]
        showDirs: false
        sortField: FolderListModel.Name
        onStatusChanged: if (status === FolderListModel.Ready)
            root.load()
    }
}
