// What the background apps add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/tray.qml, with
// their QML as the module qs.tray beside it: the icons of the applications
// running in the background on the bars, while there are any, with each
// one's menu as a panel, and how they stand, their option in Settings > Bars.
pragma Translator: "tray"
import QtQuick
import qs.services
import qs.tray

Extension {
    name: "tray"
    api: 2
    items: ({
        tray: { label: qsTr("Background apps"), kind: "widget", component: icons, panel: menu,
            icon: "M1.5 6h3.5v4h-3.5zM6.25 6h3.5v4h-3.5zM11 6h3.5v4h-3.5z", needed: Tray.items.length > 0,
            place: { bar: "system", align: "center", order: 10 },
            options: [
                { label: qsTr("Icons"), detail: qsTr("Side by side, or stacked until the pointer is on them"), kind: "choice",
                  options: [[qsTr("Side by side"), "Side by side"], [qsTr("Stacked"), "Stacked"]], selected: Tray.icons, select: o => Tray.icons = o },
            ] },
    })

    property Component icons: Component { TrayIcons {} }
    property Component menu: Component { TrayMenu {} }
}
