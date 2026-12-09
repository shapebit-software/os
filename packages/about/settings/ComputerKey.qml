// The computer's recovery key, which opens its disk when the TPM refuses
// (packages/boot/computer-key): a new one, for an administrator, through
// pkexec, which the polkit agent asks the password for. The TPM unseals the
// disk key only while the computer starts, so the key is made then: asked
// for here, made at the restart, shown here, and, once the person has it,
// the earlier ones wiped. The key shows until the page closes
// (KeyKeeper.qml), never kept on disk.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.account

Singleton {
    id: computer

    readonly property KeyKeeper keeper: KeyKeeper {
        name: "computer-key"
        fileName: `Recovery key for ${Account.hostname}'s disk`
    }
    property string error
    // A key is asked for, for the next start; it was made at this one; the
    // earlier keys were wiped on this page.
    property bool asked
    property bool ready
    property bool kept
    readonly property bool busy: step.running

    function refresh() {
        state.running = true;
    }
    function ask() {
        run("ask");
    }
    function cancel() {
        run("cancel");
    }
    function show() {
        run("show");
    }
    function keep() {
        run("keep");
    }
    function restart() {
        Quickshell.execDetached(["systemctl", "reboot"]);
    }
    function forget() {
        error = "";
        kept = false;
        keeper.forget();
    }
    function run(which: string) {
        error = "";
        step.which = which;
        step.running = true;
    }

    // Whether a key is asked for, and made: no secret, so no password.
    Process {
        id: state

        command: ["sh", "-c", "test -e /var/lib/disk-keys/new-recovery-key && echo asked; test -e /run/disk-keys/recovery-key && echo ready; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                computer.asked = text.includes("asked");
                computer.ready = text.includes("ready");
            }
        }
    }

    Process {
        id: step

        property string which

        command: ["pkexec", "/usr/libexec/computer-key", which]
        stdout: StdioCollector {
            onStreamFinished: {
                // Nothing when the password was not given: pkexec did not
                // run it.
                if (!text)
                    return;
                let answer = {};
                try {
                    answer = JSON.parse(text);
                } catch (e) {}
                if (answer.error) {
                    computer.error = answer.error;
                } else if (answer.key) {
                    computer.keeper.show(answer.key);
                } else if (step.which === "keep") {
                    computer.kept = true;
                    computer.keeper.forget();
                }
                computer.refresh();
            }
        }
    }
}
