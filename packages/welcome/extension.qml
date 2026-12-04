// What Welcome adds to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which its package installs as the shell's extensions/welcome.qml, with its
// QML as the module qs.welcome beside it: Welcome, with the steps that
// extensions add (Extension.welcome), which opens with the session until it
// is done, its row in Settings > Account, and its reminder, which waits for
// the network from the start. It provides `welcome`, which opens it.
pragma Translator: "welcome"
import QtQuick
import qs.services
import qs.welcome

Extension {
    // Welcome's reminder waits for the network from the start.
    readonly property bool reminding: SetupReminder.waiting

    name: "welcome"
    api: 2
    surfaces: [dialog]
    provides: ({ welcome: () => WelcomeSettings.open("") })
    rows: ({ account: [
        { label: qsTr("Welcome"), detail: qsTr("The network, the browser, and the ways around"), value: qsTr("Open"),
          open: () => {
              const screen = Settings.openOn;
              Settings.openOn = "";
              WelcomeSettings.open(screen);
          } },
    ] })

    property Component dialog: Component { Welcome {} }
}
