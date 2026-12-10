// What About adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/about.qml, with its
// QML as the module qs.about beside it: Settings > About, what the computer
// is and runs, how it is kept safe, with a new recovery key for the disk,
// and its Storage page; the licenses add
// their rows and page after these (packages/licenses).
pragma Translator: "about"
import QtQuick
import Quickshell
import qs.about
import qs.account
import qs.services
import qs.updates

Extension {
    readonly property var storage: About.storage
    // Starts the notifications as the homes run out of room.
    readonly property string storageLevel: StorageWarning.level
    // Starts the notification after the TPM was let open the disk again.
    readonly property bool resealed: TpmNotice.resealed
    // The details as text, for a bug report or the assistant: in English,
    // as whoever reads a report reads it.
    readonly property string details: [
        `Device name: ${About.deviceName}`,
        `Model: ${About.model}`,
        `Processor: ${About.processor}`,
        `Memory: ${About.memory}`,
        `Graphics: ${About.graphics}`,
        `System: ${Account.system} ${Account.version}`,
        `Secure Boot: ${About.secureBoot || "Not available"}`,
        `System files: ${About.sealed ? "Sealed" : "Not sealed"}`,
        `Home: ${About.homeEncrypted ? "Encrypted" : "Not encrypted"}`,
    ].join("\n")

    name: "about"
    api: 2
    sections: [
        { id: "about", name: qsTr("About"), icon: "M2 8a6 6 0 1 0 12 0a6 6 0 1 0-12 0zM8 7.2v4M8 4.8v.1",
          group: "system", before: "apps", rows: [
            { label: qsTr("Device name"), detail: qsTr("As other devices see it, such as over Bluetooth; needs an administrator"),
              kind: "control", control: nameField },
            { label: qsTr("Model"), detail: About.model, kind: "info" },
            { label: qsTr("Processor"), detail: About.processor, kind: "info" },
            { label: qsTr("Memory"), detail: About.memory, kind: "info" },
            { label: qsTr("Graphics"), detail: About.graphics, kind: "info" },
            { label: qsTr("Storage"), detail: storage.disk ? qsTr("%1 free of %2").arg(About.size(storage.disk.free)).arg(About.size(storage.disk.total)) : "",
              value: qsTr("Show"), open: () => Extensions.openPage("storage") },
            { label: qsTr("System"), detail: Account.system, value: OsUpdate.describe(Account.version) },
            { label: qsTr("Copy details"), detail: qsTr("The device, its parts, and the system, as text, for a bug report"), kind: "button",
              action: qsTr("Copy"), run: () => Quickshell.execDetached(["wl-copy", details]) },
            { label: qsTr("Security"), kind: "heading" },
            { label: qsTr("Secure Boot"), kind: "info",
              detail: About.secureBoot === "On" ? qsTr("On: the computer starts only signed systems")
                  : About.secureBoot === "Off" ? qsTr("Off: turn it on in the firmware's settings, so that nothing else starts in ShapeBit's place")
                  : qsTr("This computer has none") },
            { label: qsTr("System files"), kind: "info",
              detail: About.sealed ? qsTr("Sealed: every file of the system is checked against the signed image as it is read")
                  : qsTr("Not sealed: this build's files are not checked") },
            { label: qsTr("Your home"), kind: "info",
              detail: About.homeEncrypted ? qsTr("Encrypted with your password: while you are signed out, no one can read it")
                  : qsTr("Not encrypted") },
            { label: qsTr("Computer recovery key"), value: qsTr("Make a new key"),
              detail: qsTr("Unlocks the disk if the computer can’t by itself; needs an administrator"),
              open: () => Extensions.openPage("computer-key") },
        ] },
    ]
    pages: ({
        "computer-key": { title: qsTr("Computer recovery key"), section: "about", component: computerKey },
        "storage": { title: qsTr("Storage"), section: "about", rows: [
            { label: qsTr("Free"), kind: "info",
              detail: storage.disk ? qsTr("%1 of %2 on this computer's disk").arg(About.size(storage.disk.free)).arg(About.size(storage.disk.total)) : "" },
            { label: qsTr("Your home"), kind: "info",
              detail: storage.home ? `${About.size(storage.home.used)} used of ${About.size(storage.home.total)}, your files and your apps' data` : "" },
            { label: qsTr("Apps"), detail: qsTr("%1; parts no app uses go with the daily updates").arg(About.size(storage.apps ?? 0)),
              value: qsTr("Manage"), open: () => Extensions.openSection("apps") },
            { label: qsTr("Extras"), detail: qsTr("%1, such as the assistant's models, for everyone on this computer").arg(About.size(storage.extras ?? 0)),
              value: qsTr("Manage"), open: () => Extensions.openSection("assistant") },
            { label: qsTr("Trash"), detail: About.size(storage.trash ?? 0), kind: "button",
              action: qsTr("Empty"), run: () => About.emptyTrash() },
        ] },
    })

    property Component nameField: Component { NameField {} }
    property Component computerKey: Component { ComputerKeyPage {} }
}
