// What updates add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/updates.qml, with their
// QML as the module qs.updates beside it: Settings > Updates, the running
// system and its updates, and for the system menu, whether one waits for the
// restart.
import QtQuick
import qs.updates
import qs.services
import qs.account

Extension {
    name: "updates"
    api: 2
    sections: [
        { id: "updates", name: "Updates", icon: "M13 8a5 5 0 1 1-1.5-3.6M11.8 1.8v2.8H9", group: "system", after: "downloads", rows: [
            { label: "System", detail: Account.system, value: OsUpdate.describe(OsUpdate.version) },
            { label: "System updates", detail: OsUpdate.stateText,
              value: OsUpdate.checking ? "Checking…" : "Check now",
              open: () => OsUpdate.checking || OsUpdate.checkNow() },
            ...(OsUpdate.previous ? [{ label: "Previous release",
              detail: "Still installed: start it at the next restart if this one has a problem; a later update comes back",
              value: "Go back", open: () => OsUpdate.goBack() }] : []),
        ] },
    ]
    provides: ({ "update-ready": () => OsUpdate.ready })
}
