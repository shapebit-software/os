// What the themes add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/themes.qml, with
// its QML as the module qs.themes beside it: in Settings > Desktop, the
// themes of the light and the dark appearance, and the Themes page to choose
// them, see them for a moment, and add one's own.
import QtQuick
import qs.controls
import qs.services
import qs.themes

Extension {
    name: "themes"
    api: 2
    rows: ({ desktop: [
        { label: "Light theme", detail: "Popovers, panels, and windows in the light appearance", kind: "value",
          value: Theme.lightTheme.title, open: () => Extensions.openPage("themes"),
          changed: Settings.changed("lightTheme"), reset: () => Settings.resetKeys(["lightTheme"]) },
        { label: "Dark theme", detail: "Popovers, panels, and windows in the dark appearance", kind: "value",
          value: Theme.darkTheme.title, open: () => Extensions.openPage("themes"),
          changed: Settings.changed("darkTheme"), reset: () => Settings.resetKeys(["darkTheme"]) },
    ] })
    pages: ({
        "themes": { title: "Themes", section: "desktop", component: page },
    })

    property Component page: Component { ThemesPage {} }
}
