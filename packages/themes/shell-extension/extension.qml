// What the themes add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/themes.qml, with
// its QML as the module qs.themes beside it: in Settings > Appearance, the
// themes of the light and the dark appearance, and the Themes page to choose
// them, see them for a moment, and add one's own.
pragma Translator: "themes"
import QtQuick
import qs.controls
import qs.services
import qs.themes

Extension {
    name: "themes"
    api: 2
    rows: ({ appearance: [
        { label: qsTr("Light theme"), detail: qsTr("Popovers, panels, and windows when the theme is light"), kind: "value",
          value: ThemeSettings.titleOf(Theme.lightTheme), open: () => Extensions.openPage("themes"),
          changed: Settings.changed("lightTheme"), reset: () => Settings.resetKeys(["lightTheme"]) },
        { label: qsTr("Dark theme"), detail: qsTr("Popovers, panels, and windows when the theme is dark"), kind: "value",
          value: ThemeSettings.titleOf(Theme.darkTheme), open: () => Extensions.openPage("themes"),
          changed: Settings.changed("darkTheme"), reset: () => Settings.resetKeys(["darkTheme"]) },
    ] })
    pages: ({
        "themes": { title: qsTr("Themes"), section: "appearance", component: page },
    })

    property Component page: Component { ThemesPage {} }
}
