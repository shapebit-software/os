// The person's recovery key, which opens their home in the password's place
// if they forget it (recovery/recovery-key): whether they have one, from the
// home's record; making a new one, which replaces it, alone or with a new
// password, since a home with a key changes its password only with a new
// key (PasswordPage.qml); its QR code, for a
// phone to keep; and copying it, or saving it to a USB stick. Until they have
// one, every sign-in brings a notification that opens Settings > Account,
// once Welcome, which offers it first, is closed (RecoveryKeyPage.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.account
import qs.notifications
import qs.welcome

Singleton {
    id: recovery

    // Whether the home has a key; unknown until read.
    property bool has
    property bool known
    // The key just made, shown until the page closes; never kept on disk.
    property string key
    property string error
    property string saveError
    readonly property bool busy: maker.running
    // The QR code of the key, an SVG in the runtime folder, which is memory.
    readonly property string qrPath: `${Quickshell.env("XDG_RUNTIME_DIR")}/recovery-key.svg`
    property int qrVersion
    // The USB sticks mounted for the person, by their folder.
    property list<string> sticks
    // Where the key was saved, or "".
    property string saved

    function read() {
        reader.running = true;
        finder.running = true;
    }
    function make(password: string) {
        run({ PASSWORD: password });
    }
    // The password, from `current`, which may be the key, to `next`.
    function change(current: string, next: string) {
        run({ PASSWORD: current, NEWPASSWORD: next });
    }
    function run(environment: var) {
        forget();
        maker.environment = environment;
        maker.running = true;
    }
    // Whether the last run did what it was asked.
    signal done(bool ok)

    function forget() {
        key = "";
        saved = "";
        error = "";
        saveError = "";
        Quickshell.execDetached(["rm", "-f", qrPath]);
    }
    function copy() {
        Quickshell.execDetached(["sh", "-c", 'printf %s "$KEY" | wl-copy'], { KEY: key });
    }
    function save(stick: string) {
        saveError = "";
        saver.environment = { KEY: key };
        saver.command = ["sh", "-c", 'printf "%s\\n" "$KEY" > "$1" && sync', "sh",
                         `${stick}/Recovery key for ${Account.user} on ${Account.hostname}.txt`];
        saver.running = true;
    }

    Component.onCompleted: read()

    // Each sign-in, once Welcome is closed, while there is no key; once per
    // sign-in, as the shell may start again within it.
    readonly property bool due: known && !has && WelcomeSettings.welcomeOn === ""
    onDueChanged: if (due) reminder.running = true

    Process {
        id: reminder

        command: ["sh", "-c", 'f="$XDG_RUNTIME_DIR/recovery-key-reminded"; [ ! -e "$f" ] && touch "$f"']
        onExited: code => { // qmllint disable signal-handler-parameters
            if (code === 0)
                Notifications.post(qsTr("Account"), "dialog-password", qsTr("Make a recovery key"),
                    qsTr("It opens your home if you forget your password: without it, no one can."), "settings:account", false);
        }
    }

    Process {
        id: reader

        command: ["homectl", "inspect", "--json=short", Account.user]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    recovery.has = (JSON.parse(text).recoveryKeyType ?? []).length > 0;
                    recovery.known = true;
                } catch (e) {}
            }
        }
    }
    Process {
        id: maker

        command: ["/usr/libexec/desktop/recovery-key"]
        stdout: StdioCollector {
            onStreamFinished: {
                let answer = {};
                try {
                    answer = JSON.parse(text);
                } catch (e) {}
                if (answer.key) {
                    recovery.key = answer.key;
                    recovery.has = true;
                    qr.environment = { KEY: answer.key };
                    qr.running = true;
                }
                const error = answer.error ?? "";
                if (error || !answer.key)
                    recovery.error = error.includes("incorrect") ? qsTr("The password is wrong")
                        : error.startsWith("Password too weak: ") ? qsTr("Too weak: %1").arg(error.slice(19))
                        : error || qsTr("No key was made");
                recovery.done(!answer.error && !!answer.key);
            }
        }
        onRunningChanged: if (!running) maker.environment = {}
    }
    Process {
        id: qr

        command: ["sh", "-c", 'printf %s "$KEY" | qrencode -t SVG -m 2 -o "$1"', "sh", recovery.qrPath]
        onRunningChanged: {
            if (running)
                return;
            qr.environment = {};
            recovery.qrVersion += 1;
        }
    }
    Process {
        id: finder

        command: ["sh", "-c", 'for d in /run/media/"$USER"/*/; do [ -w "$d" ] && printf "%s\\n" "${d%/}"; done']
        stdout: StdioCollector {
            onStreamFinished: recovery.sticks = text.split("\n").filter(s => s)
        }
    }
    Process {
        id: saver

        onExited: code => { // qmllint disable signal-handler-parameters
            if (code === 0)
                recovery.saved = saver.command[saver.command.length - 1];
            else
                recovery.saveError = qsTr("It could not be saved there");
            saver.environment = {};
        }
    }
}
