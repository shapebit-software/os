// The apps that open each kind of file or link, in Settings > Apps > Default
// apps (defaults.js): read with `gio mime` as the page shows, and set for
// each of a kind's types in the person's mimeapps.list, which Welcome's
// browser and the portal's "Always use" set too. A kind shows only when more
// than one app can open it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "defaults.js" as Logic

Singleton {
    id: defaults

    // { TYPE: { current, apps } }, by the first type of each kind.
    property var read: ({})
    // The kinds, each { name, detail, types, current, apps }.
    readonly property var kinds: Logic.kinds.map(k => Object.assign({}, k, read[k.types[0]] ?? { current: "", apps: [] }))
    readonly property var choices: kinds.filter(k => k.apps.length > 1)

    // An app's name, by its desktop ID.
    function nameOf(id: string): string {
        return DesktopEntries.byId(id)?.name ?? id;
    }

    function refresh() {
        reader.running = true;
    }

    // Read again as Settings opens, since apps come and go.
    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (Settings.openOn)
                defaults.refresh();
        }
    }

    function set(kind: var, app: string) {
        setter.command = ["sh", "-c", 'app=$1; shift; for t; do gio mime "$t" "$app.desktop" >/dev/null || exit; done', "sh", app, ...kind.types];
        setter.running = true;
    }

    Process {
        id: reader

        command: ["sh", "-c", 'for t; do echo "--- $t"; LC_ALL=C gio mime "$t"; done', "sh", ...Logic.kinds.map(k => k.types[0])]
        stdout: StdioCollector {
            onStreamFinished: defaults.read = Logic.parse(text)
        }
    }
    Process {
        id: setter

        onRunningChanged: {
            if (!running)
                reader.running = true;
        }
    }
}
