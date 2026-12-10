// What the extras add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/extras.qml, with their
// QML as the module qs.extras beside it: Welcome's step that offers them.
// Extensions that offer one in Settings, such as the assistant, import qs.extras
// for its control (ExtraControl.qml).
pragma Translator: "extras"
import QtQuick
import qs.extras
import qs.services

Extension {
    name: "extras"
    api: 2
    welcome: [
        { id: "extras", order: 30, online: true, title: qsTr("Optional downloads"), shown: Offered.list.length > 0,
          waiting: !Extras.listed, component: step, choices: Offered.choices, reset: () => Offered.offer(),
          text: qsTr("These run on this computer. Turn off any you don't want, and get them later in Settings > Assistant.") },
    ]

    property Component step: Component { ExtrasStep {} }
}
