// The panels of one screen (Popout.qml); Shell.panel says which one is open:
// what extensions add (Extensions.panels), the items' and those no item
// opens, such as the window menu.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services

Scope {
    id: panels

    required property ShellScreen modelData

    Instantiator {
        model: Extensions.panels

        delegate: QtObject {
            id: made

            required property Component modelData
            readonly property var panel: modelData.createObject(panels,
                { screen: panels.modelData, screenName: panels.modelData?.name ?? "" })

            Component.onDestruction: made.panel?.destroy()
        }
    }
}
