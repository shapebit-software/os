// Firmware updates, which fwupd finds in the LVFS's metadata
// (fwupd-refresh.timer refreshes it daily): the devices with one, and Install,
// which fwupd asks an administrator for (its polkit actions). A computer's
// own firmware (UEFI) installs at the next restart, and changes what the TPM
// measures, so the computer asks for the recovery key once, after which it
// opens the disk by itself again (packages/boot/README.md).
pragma Singleton
pragma Translator: "updates"
import QtQuick
import Quickshell
import Quickshell.Io
import "firmware.js" as Logic

Singleton {
    id: firmware

    // The updates, as Logic.updates gives them: [{ name, version }].
    property var updates: []
    readonly property bool installing: installer.running
    // The last install's outcome: "", "done" or "failed".
    property string outcome: ""

    readonly property string stateText: {
        if (installing)
            return qsTr("Installing…");
        if (outcome === "done")
            return qsTr("Installed. Some updates finish at the next restart; the computer may then ask for the recovery key once.");
        if (outcome === "failed")
            return qsTr("The update failed. Nothing changed.");
        if (!updates.length)
            return qsTr("Up to date");
        return qsTr("%1. The computer may ask for the recovery key once after it: keep it at hand.")
            .arg(updates.map(update => `${update.name} ${update.version}`).join(", "));
    }

    function check() {
        reader.running = true;
    }
    function install() {
        outcome = "";
        installer.running = true;
    }

    Timer {
        interval: 6 * 60 * 60 * 1000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: firmware.check()
    }

    Process {
        id: reader

        command: ["fwupdmgr", "get-updates", "--json", "--no-unreported-check"]
        stdout: StdioCollector {
            onStreamFinished: firmware.updates = Logic.updates(text)
        }
    }
    Process {
        id: installer

        command: ["fwupdmgr", "update", "--assume-yes", "--no-reboot-check", "--no-unreported-check"]
        onExited: code => { // qmllint disable signal-handler-parameters
            firmware.outcome = code === 0 ? "done" : "failed";
            firmware.check();
        }
    }
}
