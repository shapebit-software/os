// The computer's recovery key, which opens its disk when the TPM refuses
// (packages/boot/computer-key): making a new one, for an administrator,
// through pkexec, which the polkit agent asks the password for; the
// earlier one stops working. The new key shows until the page closes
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
    readonly property bool busy: maker.running

    function make() {
        forget();
        maker.running = true;
    }
    function forget() {
        error = "";
        keeper.forget();
    }

    Process {
        id: maker

        command: ["pkexec", "/usr/libexec/computer-key"]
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
                if (answer.key)
                    computer.keeper.show(answer.key);
                else
                    computer.error = answer.error || qsTr("No key was made");
            }
        }
    }
}
