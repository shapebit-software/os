// A bar of one screen, by its record (Shell.qml): a band along its edge with
// the bar's fill behind its items, such as the system bar, or one that
// floats a gap off its edge with each item on glass of its own, such as the
// dock. Its items align at its start, the left or top, its center, or its
// end, the right or bottom, each in order. On a bar deep enough, two
// half-size buttons share a slot, one above the other across the bar.
pragma ComponentBehavior: Bound
import QtQuick
import Themes
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.controls

PanelWindow {
    id: window

    required property ShellScreen modelData
    // The bar's name, as Settings.bars has it, such as "system" or "dock".
    required property string name

    // Whether it floats, its items each on glass of its own.
    readonly property bool dock: Shell.floats(name)
    readonly property string edge: Shell.edgeOf(name)
    readonly property bool vertical: edge === "Left" || edge === "Right"
    // Its band's fill, none for a bar that floats, and the roles of its items
    // over it or the wallpaper (Theme.over).
    readonly property string bandFill: dock ? "None" : Shell.bar(name).fill ?? "None"
    // Its colors: "Wallpaper", by how light it is behind, the "Theme"'s, or
    // always "Light" or "Dark".
    readonly property string barColors: Shell.bar(name).colors ?? "Wallpaper"
    readonly property Roles wallpaperRoles: Theme.over(edge, bandFill, barColors)
    // The size of the items across the window.
    readonly property int size: Shell.sizeOf(name)
    // How far the bar reaches into the screen, where panels open.
    readonly property real depth: Shell.depthOf(name)
    // How far the maps' layout buttons stand past the items toward the
    // screen's middle (WorkspaceMap.qml).
    readonly property int buttonReach: 10
    // The window reaches past the bar toward the screen's middle far enough
    // to hold those buttons, whatever the gap, so the windows there do not
    // hide them; the dock's reaches at least the gap, where the pointer
    // moves from a map to its button.
    readonly property real reach: Math.max(dock ? Theme.gap : 0, buttonReach - (depth - content.inset - size))

    // Where one of the bar's items is on its screen: { screen, rect, edge,
    // depth }, for what opens beside it.
    function place(item: Item): var {
        const at = item.mapToItem(null, 0, 0);
        const x = at.x + (edge === "Right" ? window.modelData.width - window.width : 0);
        const y = at.y + (edge === "Bottom" ? window.modelData.height - window.height : 0);
        return { screen: window.modelData.name, rect: Qt.rect(x, y, item.width, item.height), edge, depth };
    }

    // Opens a panel beside one of the bar's items.
    function open(panel: string, item: Item) {
        const at = place(item);
        Shell.toggle(panel, at.screen, at.rect, at.edge, at.depth);
    }

    screen: modelData
    WlrLayershell.layer: WlrLayer.Top
    // The compositor blurs behind the system bar (compositor/hyprland.lua).
    WlrLayershell.namespace: dock ? "dock" : "bar"
    anchors {
        top: edge !== "Bottom"
        bottom: edge !== "Top"
        left: edge !== "Right"
        right: edge !== "Left"
    }
    implicitWidth: vertical ? depth + reach : 0
    implicitHeight: vertical ? 0 : depth + reach
    // The dock's tiles stop a gap off it; the compositor adds that gap.
    exclusiveZone: depth
    color: "transparent"
    // The dock takes input only on its items and the space toward the
    // screen's middle beside them; the rest of its band passes through.
    mask: Region {
        item: window.dock ? null : fill

        Region { item: window.dock ? content : null }
        Region { item: window.dock ? reachArea : null }
    }

    Component.onCompleted: Shell.bars = [...Shell.bars, window]
    Component.onDestruction: Shell.bars = Shell.bars.filter(b => b !== window)

    // The system bar's fill, as deep as the bar: glass, which the compositor
    // blurs, a solid color, or none.
    Rectangle {
        id: fill
        x: window.edge === "Right" ? window.width - width : 0
        y: window.edge === "Bottom" ? window.height - height : 0
        width: window.vertical ? window.depth : window.width
        height: window.vertical ? window.height : window.depth
        visible: !window.dock
        color: Theme.barFill(window.bandFill, window.barColors)
    }

    // A click on the bar but off its items closes the open panel, and the
    // assistant's over the windows; they stay open for clicks on the bars
    // otherwise (Popout.qml, AssistantDock.qml).
    TapHandler {
        onTapped: point => {
            for (const part of content.children) {
                const at = part.mapFromItem(null, point.position.x, point.position.y);
                if (part.childAt?.(at.x, at.y))
                    return;
            }
            // A panel whose item keeps it open stays, such as the
            // assistant's bubbles.
            if (!(Extensions.items[Shell.panel]?.keepsOpen ?? false))
                Shell.close();
            Extensions.clickedOff();
        }
    }

    // The items, a gap off the edge for the dock.
    Item {
        id: content

        readonly property real inset: window.dock ? Theme.gap : (window.depth - window.size) / 2

        x: window.edge === "Right" ? window.width - inset - width : window.vertical ? inset : 0
        y: window.edge === "Bottom" ? window.height - inset - height : !window.vertical ? inset : 0
        width: window.vertical ? window.size : window.width
        height: window.vertical ? window.height : window.size

        Repeater {
            model: Shell.aligns

            GridLayout {
                id: aligned

                required property string modelData
                readonly property real margin: window.dock ? Theme.gap : 10

                flow: window.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                rowSpacing: window.dock ? 4 : 2
                columnSpacing: window.dock ? 4 : 2
                x: window.vertical ? 0 : modelData === "start" ? margin
                    : modelData === "end" ? content.width - margin - width : (content.width - width) / 2
                y: !window.vertical ? 0 : modelData === "start" ? margin
                    : modelData === "end" ? content.height - margin - height : (content.height - height) / 2

                // Each slot holds one item, or two half-size ones across
                // the bar.
                Repeater {
                    model: Shell.slots(window.name, aligned.modelData)

                    GridLayout {
                        id: slot

                        required property var modelData

                        flow: window.vertical ? GridLayout.LeftToRight : GridLayout.TopToBottom
                        rowSpacing: 4
                        columnSpacing: 4

                        Repeater {
                            model: slot.modelData

                            ShellItem {
                                bar: window
                            }
                        }
                    }
                }
            }
        }
    }

    // The gap toward the screen's middle along the dock; past it, the
    // windows take the pointer.
    Item {
        id: reachArea
        x: window.edge === "Left" ? content.x + content.width : window.edge === "Right" ? content.x - width : 0
        y: window.edge === "Top" ? content.y + content.height : window.edge === "Bottom" ? content.y - height : 0
        width: window.vertical ? Theme.gap : window.width
        height: window.vertical ? window.height : Theme.gap
    }
}
