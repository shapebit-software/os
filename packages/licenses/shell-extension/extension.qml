// What licenses adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/licenses.qml, with its
// QML as the module qs.licenses beside it: in Settings > About, the
// Licenses page, what the system and its downloads are made of, and under
// which licenses, and where their sources are.
pragma Translator: "licenses"
import QtQuick
import qs.licenses
import qs.services
import qs.account

Extension {
    name: "licenses"
    api: 2
    rows: ({ about: [
        { label: qsTr("Licenses"), kind: "heading" },
        { label: qsTr("Licenses and notices"), detail: qsTr("Read the installed materials for each component"), value: qsTr("Read"),
          open: () => Extensions.openPage("licenses") },
        { label: qsTr("Sources"), detail: qsTr("Each version's sources are published next to it: %1").arg(`ghcr.io/shapebit-software/desktop:${Account.version}-sources`),
          value: qsTr("Read"), open: () => Settings.openLink("https://shapebit.software/docs/license/#sources") },
    ] })
    pages: ({ "licenses": { title: qsTr("Licenses and notices"), section: "about", component: page } })

    property Component page: Component { LicensesPage {} }
}
