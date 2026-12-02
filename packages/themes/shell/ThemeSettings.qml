// The themes to choose from, and the person's own, added and removed, for
// Settings' Themes (ThemesPage.qml), by importing/theme-import, as the
// person. Which theme each appearance shows is the shell's setting
// (Settings.lightTheme, darkTheme); a theme added is chosen for its kind.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Themes
import qs.services

Singleton {
    id: settings

    readonly property string helper: "/usr/libexec/desktop/theme-import"
    // Each { id, title, kind, origin }, origin "shapebit", "system", or
    // "mine": ShapeBit's, then the system's, then the person's own.
    property var themes: []
    readonly property var lightThemes: themes.filter(theme => theme.kind === "light")
    readonly property var darkThemes: themes.filter(theme => theme.kind === "dark")
    // Whether a theme is being added or removed.
    readonly property bool busy: importer.running

    // Why the last one was not added or removed.
    signal refused(string why)

    function refresh() {
        lister.running = true;
    }
    function add(path: string) {
        importer.run(["add", path]);
    }
    function remove(id: string) {
        importer.run(["remove", id]);
    }
    // The setting of the appearance a theme is for.
    function choose(id: string, kind: string) {
        if (kind === "dark")
            Settings.darkTheme = id;
        else
            Settings.lightTheme = id;
    }

    Component.onCompleted: refresh()

    Process {
        id: lister

        command: [settings.helper, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    settings.themes = JSON.parse(text).themes ?? [];
                } catch (e) {
                    settings.themes = [];
                }
            }
        }
    }

    Process {
        id: importer

        property string action

        function run(args: var) {
            action = args[0];
            command = [settings.helper, ...args];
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
                    settings.refused(result.error);
                    return;
                }
                // Read again, such as one added under a name it had before.
                Themes.reload();
                settings.refresh();
                if (importer.action === "add") {
                    settings.choose(result.id, Themes.named(result.id, "").kind);
                } else {
                    // One removed that was chosen gives way to ShapeBit's.
                    if (Settings.lightTheme === result.id)
                        Settings.resetKeys(["lightTheme"]);
                    if (Settings.darkTheme === result.id)
                        Settings.resetKeys(["darkTheme"]);
                }
            }
        }
    }
}
