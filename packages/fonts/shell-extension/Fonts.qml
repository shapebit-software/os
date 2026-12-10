// The fonts installed, read as Settings first opens and after one is
// added, and the person's choices, written as fontconfig rules in their
// fontconfig folder (fonts.js), which apps follow as they start, and GTK
// through its settings, which name the roles (packages/fonts); the shell's
// own text follows at once (Theme.font, Theme.mono). A font file of the
// person's own is added to their fonts folder, for them only, and to the
// shell at once.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.fonts
import "fonts.js" as Logic

Singleton {
    id: fonts

    property list<string> families
    // The font files added since the shell started, which it loads itself:
    // Qt reads the fonts installed once, as it starts.
    property list<string> added
    // What adding a font did, or "".
    property string message
    readonly property var roles: Logic.roles

    readonly property string config: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"
    readonly property string data: Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share"
    // fontconfig reads only the files of its conf.d whose names start with
    // two digits (50-user.conf includes the person's).
    readonly property string file: config + "/fontconfig/conf.d/50-chosen-fonts.conf"

    function chosen(): var {
        return { ui: FontSettings.ui, sansSerif: FontSettings.sansSerif,
                 serif: FontSettings.serif, monospace: FontSettings.monospace };
    }

    // As the settings load, and as they change: once for several at a time.
    function apply() {
        Qt.callLater(write);
    }
    function write() {
        writer.command = ["sh", "-c", 'mkdir -p "${1%/*}" && printf %s "$2" >"$1"', "sh", file, Logic.rules(chosen())];
        writer.running = true;
    }

    // A font file, picked in the portal's file chooser.
    function choose() {
        message = "";
        Extensions.provided("choose-file")({
            title: qsTr("Add a font"),
            accept: qsTr("Add"),
            filters: [{ name: qsTr("Fonts"), patterns: ["*.otf", "*.ttf", "*.otc", "*.ttc", "*.woff2"] }],
        }, paths => {
            if (paths.length)
                add(paths[0]);
        });
    }
    function add(path: string) {
        adder.file = data + "/fonts/" + path.split("/").pop();
        adder.command = ["sh", "-c", 'family=$(fc-scan --format "%{family[0]}\\n" "$1" | head -n 1); [ -n "$family" ] || exit 3; '
            + 'mkdir -p "$2" && cp -- "$1" "$2/" && fc-cache "$2" && printf %s "$family"', "sh", path, data + "/fonts"];
        adder.running = true;
    }

    Process {
        id: writer
    }
    Process {
        id: adder

        property string file

        stdout: StdioCollector {
            id: addedFamily
        }
        onExited: code => { // qmllint disable signal-handler-parameters
            fonts.message = code === 0 ? qsTr("%1 is added").arg(addedFamily.text) : code === 3 ? qsTr("That is not a font file") : qsTr("Could not add it");
            if (code === 0)
                fonts.added = [...fonts.added, file];
            lister.running = true;
        }
    }
    Instantiator {
        model: fonts.added

        delegate: FontLoader {
            required property string modelData

            source: "file://" + modelData
        }
    }

    // The shell's text, at once: the family chosen, or else the role's
    // system font by name, as "system-ui" would keep the family Qt found for
    // it as the shell started.
    Binding {
        target: Theme
        property: "font"
        value: FontSettings.ui || Logic.roles[0].system
    }
    Binding {
        target: Theme
        property: "mono"
        value: FontSettings.monospace || Logic.roles[3].system
    }

    Connections {
        id: opening
        target: Settings

        // As Settings opens, and as this is made with it open, such as after
        // a reload.
        Component.onCompleted: opening.onOpenOnChanged()

        function onOpenOnChanged() {
            if (Settings.openOn && !fonts.families.length)
                lister.running = true;
        }
    }
    Process {
        id: lister
        command: ["fc-list", "--format", "%{family[0]}\n"]
        stdout: StdioCollector {
            onStreamFinished: fonts.families = Logic.families(text)
        }
    }
}
