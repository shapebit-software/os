// What the extras add to the shell (packages/shell/quickshell/services/arrangement/Feature.qml),
// which their package installs as the shell's features/extras.qml, with their
// QML as the module qs.extras beside it: Welcome's step that offers them.
// Features that offer one in Settings, such as the assistant, import qs.extras
// for its control (ExtraControl.qml).
import QtQuick
import qs.extras
import qs.services

Feature {
    name: "extras"
    welcome: [
        { id: "extras", order: 30, online: true, title: "Optional downloads", shown: Offered.list.length > 0,
          waiting: !Extras.listed, component: step, choices: Offered.choices, reset: () => Offered.offer(),
          text: "These run on this computer. Turn off any you don't want, and get them later in Settings > Assistant." },
    ]

    property Component step: Component { ExtrasStep {} }
}
