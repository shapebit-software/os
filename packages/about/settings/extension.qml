// What About adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/about.qml, with its
// QML as the module qs.about beside it: Settings > About, what the computer
// is and runs, how it is kept safe, and its Storage page; the licenses add
// their rows and page after these (packages/licenses).
import QtQuick
import Quickshell
import qs.about
import qs.account
import qs.services
import qs.updates

Extension {
    readonly property var storage: About.storage
    // The details as text, for a bug report or the assistant.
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
        { id: "about", name: "About", icon: "M2 8a6 6 0 1 0 12 0a6 6 0 1 0-12 0zM8 7.2v4M8 4.8v.1",
          group: "system", before: "apps", rows: [
            { label: "Device name", detail: "As other devices see it, such as over Bluetooth; needs an administrator",
              kind: "control", control: nameField },
            { label: "Model", detail: About.model, kind: "info" },
            { label: "Processor", detail: About.processor, kind: "info" },
            { label: "Memory", detail: About.memory, kind: "info" },
            { label: "Graphics", detail: About.graphics, kind: "info" },
            { label: "Storage", detail: storage.disk ? `${About.size(storage.disk.free)} free of ${About.size(storage.disk.total)}` : "",
              value: "Show", open: () => Extensions.openPage("storage") },
            { label: "System", detail: Account.system, value: OsUpdate.describe(Account.version) },
            { label: "Copy details", detail: "The device, its parts, and the system, as text, for a bug report", kind: "button",
              action: "Copy", run: () => Quickshell.execDetached(["wl-copy", details]) },
            { label: "Security", kind: "heading" },
            { label: "Secure Boot", kind: "info",
              detail: About.secureBoot === "On" ? "On: the computer starts only signed systems"
                  : About.secureBoot === "Off" ? "Off: turn it on in the firmware's settings, so that nothing else starts in ShapeBit's place"
                  : "This computer has none" },
            { label: "System files", kind: "info",
              detail: About.sealed ? "Sealed: every file of the system is checked against the signed image as it is read"
                  : "Not sealed: this build's files are not checked" },
            { label: "Your home", kind: "info",
              detail: About.homeEncrypted ? "Encrypted with your password: while you are signed out, no one can read it"
                  : "Not encrypted" },
        ] },
    ]
    pages: ({
        "storage": { title: "Storage", section: "about", rows: [
            { label: "Free", kind: "info",
              detail: storage.disk ? `${About.size(storage.disk.free)} of ${About.size(storage.disk.total)} on this computer's disk` : "" },
            { label: "Your home", kind: "info",
              detail: storage.home ? `${About.size(storage.home.used)} used of ${About.size(storage.home.total)}, your files and your apps' data` : "" },
            { label: "Apps", detail: `${About.size(storage.apps ?? 0)}; parts no app uses go with the daily updates`,
              value: "Manage", open: () => Extensions.openSection("apps") },
            { label: "Extras", detail: `${About.size(storage.extras ?? 0)}, such as the assistant's models, for everyone on this computer`,
              value: "Manage", open: () => Extensions.openSection("assistant") },
            { label: "Trash", detail: About.size(storage.trash ?? 0), kind: "button",
              action: "Empty", run: () => About.emptyTrash() },
        ] },
    })

    property Component nameField: Component { NameField {} }
}
