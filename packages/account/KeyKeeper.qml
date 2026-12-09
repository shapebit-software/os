// A recovery key just made, as RecoveryKeyView.qml shows it, until it is
// forgotten: its QR code, for a phone to keep, an SVG in the runtime folder,
// which is memory; copying it; and saving it to a USB stick, in a file
// named `fileName`. The person's own key (RecoveryKey.qml) and the
// computer's (packages/about) each have one; `name` keeps their QR codes
// apart. The key is never kept on disk but where the person saves it.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: keeper

    required property string name
    required property string fileName
    property string key
    readonly property string qrPath: `${Quickshell.env("XDG_RUNTIME_DIR")}/${name}.svg`
    property int qrVersion
    // The USB sticks mounted for the person, by their folder.
    property list<string> sticks
    // Where the key was saved, or "".
    property string saved
    property string saveError

    function show(made: string) {
        forget();
        key = made;
        qr.environment = { KEY: made };
        qr.running = true;
    }
    function forget() {
        key = "";
        saved = "";
        saveError = "";
        Quickshell.execDetached(["rm", "-f", qrPath]);
    }
    function copy() {
        Quickshell.execDetached(["sh", "-c", 'printf %s "$KEY" | wl-copy'], { KEY: key });
    }
    function save(stick: string) {
        saveError = "";
        saver.environment = { KEY: key };
        saver.command = ["sh", "-c", 'printf "%s\\n" "$KEY" > "$1" && sync', "sh", `${stick}/${fileName}.txt`];
        saver.running = true;
    }
    function findSticks() {
        finder.running = true;
    }

    Process {
        id: qr

        command: ["sh", "-c", 'printf %s "$KEY" | qrencode -t SVG -m 2 -o "$1"', "sh", keeper.qrPath]
        onRunningChanged: {
            if (running)
                return;
            qr.environment = {};
            keeper.qrVersion += 1;
        }
    }
    Process {
        id: finder

        command: ["sh", "-c", 'for d in /run/media/"$USER"/*/; do [ -w "$d" ] && printf "%s\\n" "${d%/}"; done']
        stdout: StdioCollector {
            onStreamFinished: keeper.sticks = text.split("\n").filter(s => s)
        }
    }
    Process {
        id: saver

        onExited: code => { // qmllint disable signal-handler-parameters
            if (code === 0)
                keeper.saved = saver.command[saver.command.length - 1];
            else
                keeper.saveError = qsTr("It could not be saved there");
            saver.environment = {};
        }
    }
}
