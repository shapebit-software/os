// What the windows add to the shell (packages/shell/quickshell/services/arrangement/Extension.qml),
// which their package installs as the shell's extensions/windows.qml, with
// their QML as the module qs.windows beside it: the workspaces' maps on the
// bars, where windows move; the tabs of the Tabs and Accordion layouts, the
// handles that resize tiles, the window switcher, and the way out of full
// screen, on every screen; the layout and window menus; their shortcuts;
// and Settings > Windows.
pragma ComponentBehavior: Bound
pragma Translator: "windows"
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.controls
import qs.services
import qs.windows

Extension {
    id: windows

    // The window menu opens over the middle of the focused window.
    function openWindowMenu(focused: string) {
        const screen = Quickshell.screens.find(s => s.name === focused);
        const window = Hyprland.activeToplevel;
        const ipc = window?.lastIpcObject;
        if (!screen || !ipc?.at || window.monitor?.name !== focused) {
            Shell.close();
            return;
        }
        Shell.toggle("window", focused, Qt.rect(ipc.at[0] - screen.x, ipc.at[1] - screen.y, ipc.size[0], ipc.size[1]),
            Shell.edgeOf(Shell.barNames[0] ?? ""), 0);
    }

    name: "windows"
    api: 2
    items: ({
        workspaces: { label: qsTr("Workspaces"), kind: "widget", component: workspaces, sample: squares,
            place: { bar: "dock", align: "start", order: 20 } },
    })
    surfaces: [tabs, resizer, switcher, fullscreenExit]
    panels: [layoutMenu, windowMenu]
    shortcuts: ({
        "window-menu": screen => windows.openWindowMenu(screen),
        "switch-next": () => Switcher.step(1, false),
        "switch-previous": () => Switcher.step(-1, false),
        "switch-app-next": () => Switcher.step(1, true),
        "switch-app-previous": () => Switcher.step(-1, true),
        "switch-done": () => Switcher.done(),
    })
    sections: [
        { id: "windows", name: qsTr("Windows"), group: "desktop", after: "bars",
          icon: "M1.8 2.8h7v10.4h-7zM10.4 2.8h3.8v4.4h-3.8zM10.4 8.8h3.8v4.4h-3.8z", rows: [
            { label: qsTr("Corners"), detail: qsTr("Shape of tiled windows"), kind: "choice",
              options: [[qsTr("Straight"), "Straight"], [qsTr("Rounded"), "Rounded"]], selected: Settings.windowCorners,
              select: o => Settings.windowCorners = o },
            { label: qsTr("Decoration"), detail: qsTr("Edge treatment around windows"), kind: "choice",
              options: [[qsTr("None", "decoration"), "None"], [qsTr("Hairline"), "Hairline"], [qsTr("Shadow"), "Shadow"], [qsTr("Soft"), "Soft"]],
              selected: Settings.windowDecoration,
              select: o => Settings.windowDecoration = o },
            { label: qsTr("Gaps"), detail: qsTr("Space between tiled windows"), kind: "gaps" },
            { label: qsTr("Default layout"), detail: qsTr("Used for new workspaces"), kind: "select",
              options: ["columns", "tabs", "rows"].map(id => [Layouts.byId(id).name, id]),
              selected: WindowsSettings.defaultLayout, select: o => WindowsSettings.defaultLayout = o },
        ] },
    ]

    property Component workspaces: Component {
        BarItem {
            id: strip

            implicitWidth: maps.implicitWidth
            implicitHeight: maps.implicitHeight

            Workspaces {
                id: maps
                anchors.fill: parent
                bar: strip.bar
            }
        }
    }
    // What Settings > Bars's layout shows for them: four small maps, the
    // first the current one.
    property Component squares: Component {
        Grid {
            columns: 2
            spacing: 3

            Repeater {
                model: 4

                Rectangle {
                    required property int index
                    width: 7
                    height: 7
                    color: index === 0 ? Theme.accent : Theme.sheen(0.4)
                }
            }
        }
    }
    property Component tabs: Component { WindowTabs {} }
    property Component resizer: Component { Resizer {} }
    property Component switcher: Component { WindowSwitcher {} }
    property Component fullscreenExit: Component { FullscreenExit {} }
    property Component layoutMenu: Component { LayoutMenu {} }
    property Component windowMenu: Component { WindowMenu {} }
}
