// What licenses adds to the shell (packages/shell/quickshell/services/arrangement/Feature.qml),
// which its package installs as the shell's features/licenses.qml, with its
// QML as the module qs.licenses beside it: Settings > Licenses, what the
// system and its downloads are made of, and under which licenses.
import QtQuick
import qs.licenses
import qs.services

Feature {
    name: "licenses"
    sections: [
        // Its page is its own (LicensesPage.qml); the rows are for the search.
        { id: "licenses", name: "Licenses", icon: "M4 1.8h5.6l2.8 2.8v9.6H4zM9.4 1.8v3h3M6 8h4.4M6 10.6h4.4",
          group: "system", after: "updates", component: page, rows: [
            { label: "Licenses and notices", detail: "Read the installed materials for each component", value: "Read",
              open: () => Features.openSection("licenses") },
            { label: "Sources", detail: `Each version's sources are published next to it: ghcr.io/shapebit-software/os:${Account.version}-sources`,
              value: "Read", open: () => Settings.openLink("https://shapebit.software/docs/license/#sources") },
        ] },
    ]

    property Component page: Component { LicensesPage {} }
}
