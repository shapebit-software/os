// What licenses adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/licenses.qml, with its
// QML as the module qs.licenses beside it: in Settings > About, the
// Licenses page, what the system and its downloads are made of, and under
// which licenses, and where their sources are.
import QtQuick
import qs.licenses
import qs.services
import qs.account

Extension {
    name: "licenses"
    api: 2
    rows: ({ about: [
        { label: "Licenses", kind: "heading" },
        { label: "Licenses and notices", detail: "Read the installed materials for each component", value: "Read",
          open: () => Extensions.openPage("licenses") },
        { label: "Sources", detail: `Each version's sources are published next to it: ghcr.io/shapebit-software/os:${Account.version}-sources`,
          value: "Read", open: () => Settings.openLink("https://shapebit.software/docs/license/#sources") },
    ] })
    pages: ({ "licenses": { title: "Licenses and notices", section: "about", component: page } })

    property Component page: Component { LicensesPage {} }
}
