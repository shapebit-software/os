// What the person's own extensions add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/user-extensions.qml,
// with its QML as the module qs.userextensions beside it: their items on the
// bars, each with its panel; a section of Settings for each that has
// settings, in the Extensions group; and in Settings > Extensions, a switch
// for each, which says what it asks for before it is turned on.
import QtQuick
import qs.services
import qs.userextensions

Extension {
    // The socket the host connects to opens with the shell.
    readonly property string listening: UserExtensions.path

    name: "user-extensions"
    api: 2
    items: {
        const result = {};
        for (const [key, item] of Object.entries(UserExtensions.items)) {
            result[key] = {
                label: item.name, sample: (item.label || item.name).slice(0, 3), component: button,
                place: item.place,
            };
            if (item.panel)
                result[key].panel = panel;
        }
        return result;
    }
    sections: UserExtensions.sections
    rows: ({ extensions: UserExtensions.catalogRows((id, on, permissions) => Extensions.setUserExtension(id, on, permissions)) })

    property Component button: Component { DataItem {} }
    property Component panel: Component { DataPanel {} }
}
