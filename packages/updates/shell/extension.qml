// What updates add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/updates.qml, with their
// QML as the module qs.updates beside it: Settings > Updates, the running
// system and its updates, the firmware's (Firmware.qml), and for the system menu, whether one waits for the
// restart.
pragma Translator: "updates"
import QtQuick
import qs.updates
import qs.services

Extension {
    name: "updates"
    api: 2
    sections: [
        { id: "updates", name: qsTr("Updates"), icon: "M13 8a5 5 0 1 1-1.5-3.6M11.8 1.8v2.8H9", group: "system", after: "downloads", rows: [
            { label: qsTr("System updates"), detail: OsUpdate.stateText,
              value: OsUpdate.checking ? qsTr("Checking…") : qsTr("Check now"),
              open: () => OsUpdate.checking || OsUpdate.checkNow() },
            ...(OsUpdate.previous ? [{ label: qsTr("Previous release"),
              detail: qsTr("Still installed: start it at the next restart if this one has a problem; a later update comes back"),
              value: qsTr("Go back"), open: () => OsUpdate.goBack() }] : []),
            Firmware.updates.length && !Firmware.installing
                ? { label: qsTr("Firmware"), detail: Firmware.stateText, value: qsTr("Install"), open: () => Firmware.install() }
                : { label: qsTr("Firmware"), detail: Firmware.stateText, kind: "info" },
        ] },
    ]
    provides: ({ "update-ready": () => OsUpdate.ready })
}
