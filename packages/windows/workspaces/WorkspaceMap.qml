// The map of one workspace on a bar (Workspaces.qml): its windows where they
// are on the screen, each with its application's icon. A click on a window
// focuses it, a double click puts it in full screen, and a right click closes
// it. With two windows or more, a button on the map's side toward the
// screen's middle opens the layout menu under the pointer (LayoutMenu.qml);
// so does a right click on the map.
//
// Tabs and Accordion show one window at a time, so their maps are drawn as in
// the demo (Layouts.place): Tabs a tab bar above the shown window, Accordion
// the shown window wide between the others folded thin.
//
// Maps take drops (Dragging.qml). An application from Apps or a window from a
// map lands in a cell: on a window's cell it takes that window's place, which
// moves after the others; elsewhere it goes after the others. Meanwhile, maps
// show where the windows would be with one more, and the free cell. The
// layout button drags the workspace, which takes the place of the one it is
// dropped on.
// The windows are where they are on the screen: not mirrored.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.bar
import qs.controls
import qs.services
import qs.windows

Item {
    id: map

    required property HyprlandWorkspace modelData
    required property ShellBar bar
    required property HyprlandMonitor monitor
    readonly property ShellScreen screen: bar.modelData
    readonly property bool menuOpen: Shell.isOpen("layout", screen?.name ?? "") && Shell.workspace === modelData.id
    // A click or a drop went to this workspace or one of its windows.
    signal activated
    // The pointer is on the layout button, which lies over the map: its click
    // is the button's alone, or the map's would close the menu it opens.
    readonly property bool onButton: buttonHover.hovered

    function go() {
        Compositor.focusWorkspace(modelData.id);
        activated();
    }

    LayoutMirroring.enabled: false
    LayoutMirroring.childrenInherit: true
    // The keyboard reaches it on the bars (Super+B), and its windows after
    // it: Space or Enter goes there; the Menu key or Shift+F10 opens its
    // layouts.
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Workspace %1%2").arg(modelData.id).arg(current ? ", current" : "")
    Accessible.description: qsTr("%1 windows").arg(modelData.toplevels.values.length)
    Accessible.onPressAction: go()
    Keys.onSpacePressed: go()
    Keys.onReturnPressed: go()
    Keys.onMenuPressed: toggleMenu()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier) {
            toggleMenu();
            event.accepted = true;
        }
    }

    readonly property bool current: modelData.active
    // Its marks over the wallpaper (Theme.over): light greys over a dark one;
    // over a light one, frosted white, as the dock's glass (Glass.qml), its
    // cells with the glass's ring, by how much each shows.
    readonly property bool onLight: bar.wallpaperRoles === Theme.overLight
    readonly property color markLight: onLight ? bar.wallpaperRoles.sheen : Theme.mapLight
    readonly property color markMid: onLight ? bar.wallpaperRoles.sheen : Theme.mapMid
    readonly property color markDim: onLight ? bar.wallpaperRoles.sheen : Theme.mapDim
    readonly property color markGlow: onLight ? bar.wallpaperRoles.sheen : Theme.mapGlow
    readonly property color ring: bar.wallpaperRoles.line
    function mark(alpha: real): color {
        return onLight ? Theme.veil(alpha) : Theme.sheen(alpha);
    }
    readonly property string layout: Compositor.layoutOf(modelData.id)
    readonly property list<HyprlandToplevel> windows: modelData.toplevels.values
    // The windows in the order the layout fills its cells.
    readonly property list<HyprlandToplevel> order: {
        const known = (Compositor.tiles[modelData.id]?.order ?? [])
            .map(address => windows.find(w => w.address === address))
            .filter(w => w);
        return known.concat(windows.filter(w => !known.includes(w)));
    }
    // The space between cells on the map.
    readonly property int cellGap: 4
    // The area the tiles cover on the screen, grown by half the gap between
    // tiles on every side, so the tiles cover it without gaps.
    readonly property var reserved: monitor?.lastIpcObject.reserved ?? [0, 0, 0, 0]
    readonly property real areaX: (screen?.x ?? 0) + reserved[0] + Theme.gap / 2
    readonly property real areaY: (screen?.y ?? 0) + reserved[1] + Theme.gap / 2
    readonly property real areaWidth: (screen?.width ?? 1) - reserved[0] - reserved[2] - Theme.gap
    readonly property real areaHeight: (screen?.height ?? 1) - reserved[1] - reserved[3] - Theme.gap

    // Where the windows are drawn, if not where they are: while an
    // application or a window is dragged, where they would be with one more,
    // the last place being the free cell; for Tabs and Accordion, always.
    readonly property list<rect> preview: Dragging.tile
        ? Layouts.place(layout, windows.length + 1, areaWidth, areaHeight, shownIndex)
        : layout === "tabs" || layout === "accordion" ? Layouts.place(layout, windows.length, areaWidth, areaHeight, shownIndex) : []
    // The window Tabs or Accordion shows, by its place in `order`.
    readonly property int shownIndex: Math.max(0, order.findIndex(w => w.address === Compositor.tiles[modelData.id]?.shown))
    readonly property bool free: Dragging.tile && preview.length > 0

    // Where a window is on the area.
    function placeOf(window: HyprlandToplevel): rect {
        const ipc = window.lastIpcObject;
        const at = ipc.at ?? [0, 0];
        const size = ipc.size ?? [0, 0];
        return Qt.rect(at[0] - Theme.gap / 2 - areaX, at[1] - Theme.gap / 2 - areaY,
            size[0] + Theme.gap, size[1] + Theme.gap);
    }

    function toggleMenu() {
        const open = menuOpen;
        Shell.close();
        if (!open) {
            Shell.workspace = modelData.id;
            bar.open("layout", map);
        }
    }

    function dropTile(target: HyprlandToplevel) {
        const app = Dragging.app, window = Dragging.window;
        Dragging.clear();
        if (app) {
            Compositor.launch(app, modelData.id, target?.address ?? "");
            activated();
        } else if (window && window !== target) {
            const here = window.workspace === modelData;
            if (!here)
                Compositor.moveWindow(window.address, modelData.id);
            if (target) {
                Compositor.swapWindows(window.address, target.address);
            } else if (here) {
                // Past each window after it.
                for (const other of order.slice(order.indexOf(window) + 1))
                    Compositor.swapWindows(window.address, other.address);
            }
        }
    }

    opacity: Dragging.workspace === modelData.id ? 0.4 : 1

    TapHandler {
        enabled: !map.onButton
        onTapped: map.go()
    }
    TapHandler {
        enabled: !map.onButton
        acceptedButtons: Qt.RightButton
        onTapped: map.toggleMenu()
    }
    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }

    // Drops on the map outside its cells.
    DropArea {
        id: mapDrop

        readonly property bool active: Dragging.tile || Dragging.workspace > 0 && Dragging.workspace !== map.modelData.id

        anchors.fill: parent
        onEntered: drag => drag.accepted = active
        onDropped: {
            if (Dragging.tile) {
                map.dropTile(null);
            } else {
                Compositor.moveWorkspace(Dragging.workspace, map.modelData.id);
                Dragging.clear();
            }
        }
    }

    // The picture, brighter under the pointer.
    Item {
        anchors.fill: parent
        layer.enabled: hover.hovered
        layer.effect: MultiEffect { brightness: 0.12 }

        // An empty workspace is one plain cell.
        Rectangle {
            visible: map.windows.length === 0 && !map.free
            anchors.fill: parent
            color: map.current ? Qt.alpha(map.markGlow, 0.4) : Qt.alpha(map.markDim, 0.28)
            border.width: map.onLight ? 1 : 0
            border.color: map.ring
        }

        // The cells, laid out on an area grown by half the cell gap on every
        // side, then shrunk by as much, so cells meet the map's edges.
        Item {
            id: cells

            readonly property real sx: width / map.areaWidth
            readonly property real sy: height / map.areaHeight

            x: -map.cellGap / 2
            y: -map.cellGap / 2
            width: map.width + map.cellGap
            height: map.height + map.cellGap

            Repeater {
                model: map.modelData.toplevels

                Rectangle {
                    id: cell

                    required property HyprlandToplevel modelData

                    // The compositor reports a new window's place a moment later.
                    readonly property var ipc: modelData.lastIpcObject
                    readonly property int rank: map.order.indexOf(modelData)
                    readonly property rect area: map.preview[rank] ?? map.placeOf(modelData)
                    readonly property DesktopEntry entry: Compositor.appOf(modelData)
                    readonly property string iconSource: Quickshell.iconPath(entry?.icon ?? "", "application-x-executable")

                    visible: ipc.at !== undefined
                    x: area.x * cells.sx + map.cellGap / 2
                    y: area.y * cells.sy + map.cellGap / 2
                    width: Math.max(2, area.width * cells.sx - map.cellGap)
                    height: Math.max(2, area.height * cells.sy - map.cellGap)
                    opacity: Dragging.window === modelData ? 0.35 : 1
                    radius: Theme.rounded ? 2.5 : 0

                    function go() {
                        Compositor.focusWindow(modelData.address);
                        map.activated();
                    }

                    activeFocusOnTab: visible
                    Accessible.role: Accessible.Button
                    Accessible.name: [cell.entry?.name ?? cell.ipc.class ?? "", cell.modelData.title].filter(t => t).join(": ")
                    Accessible.onPressAction: go()
                    Keys.onSpacePressed: go()
                    Keys.onReturnPressed: go()

                    FocusRing {}
                    color: !map.current ? Qt.alpha(map.markDim, 0.55)
                        : modelData.activated ? Qt.alpha(map.markLight, 0.98)
                        : Qt.alpha(map.markMid, 0.8)
                    // The window the switcher has picked (Switcher.qml).
                    border.width: Switcher.picked === modelData ? 2 : map.onLight ? 1 : 0
                    border.color: Switcher.picked === modelData ? Theme.accent : map.ring

                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.MoveAction
                    Drag.imageSource: iconSource
                    Drag.imageSourceSize: Qt.size(32, 32)
                    Drag.onDragFinished: Dragging.clear()

                    IconImage {
                        readonly property int size: Math.min(cell.width, cell.height) >= 30 ? 22 : 14

                        anchors.centerIn: parent
                        implicitSize: size
                        visible: cell.entry !== null && size < Math.min(cell.width, cell.height)
                        source: cell.iconSource
                        opacity: map.current ? 1 : 0.5
                    }

                    // The place a drop would take.
                    Rectangle {
                        visible: cellDrop.containsDrag
                        anchors.fill: parent
                        anchors.margins: -2
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accent
                    }

                    TapHandler {
                        enabled: !map.onButton
                        onTapped: cell.go()
                        onDoubleTapped: Compositor.toggleFullscreen(cell.modelData.address)
                    }
                    TapHandler {
                        enabled: !map.onButton
                        acceptedButtons: Qt.RightButton
                        // Takes the click from the map below.
                        gesturePolicy: TapHandler.WithinBounds
                        onTapped: Compositor.closeWindow(cell.modelData.address)
                    }
                    DragHandler {
                        target: null
                        onActiveChanged: {
                            if (active) {
                                Dragging.window = cell.modelData;
                                cell.Drag.active = true;
                            }
                        }
                    }
                    DropArea {
                        id: cellDrop

                        anchors.fill: parent
                        enabled: Dragging.tile && Dragging.window !== cell.modelData
                        onDropped: map.dropTile(cell.modelData)
                    }
                }
            }

            // On a Tabs map, the shown window's own tab.
            Rectangle {
                readonly property rect area: Layouts.tab(map.shownIndex, map.preview.length, map.areaWidth, map.areaHeight)

                visible: map.layout === "tabs" && map.preview.length > 1
                x: area.x * cells.sx + map.cellGap / 2
                y: area.y * cells.sy + map.cellGap / 2
                width: Math.max(2, area.width * cells.sx - map.cellGap)
                height: Math.max(2, area.height * cells.sy - map.cellGap)
                radius: Theme.rounded ? 2.5 : 0
                color: map.current ? Qt.alpha(map.markLight, 0.98) : Qt.alpha(map.markDim, 0.55)
                border.width: map.onLight ? 1 : 0
                border.color: map.ring
            }

            // The free cell.
            Rectangle {
                readonly property rect area: map.preview[map.preview.length - 1] ?? Qt.rect(0, 0, 0, 0)

                visible: map.free
                x: area.x * cells.sx + map.cellGap / 2
                y: area.y * cells.sy + map.cellGap / 2
                width: Math.max(2, area.width * cells.sx - map.cellGap)
                height: Math.max(2, area.height * cells.sy - map.cellGap)
                color: map.current ? map.mark(0.12) : Qt.alpha(map.markDim, 0.14)
                border.width: freeDrop.containsDrag ? 2 : 1
                border.color: freeDrop.containsDrag ? Theme.accent : map.mark(map.current ? 0.45 : 0.26)

                DropArea {
                    id: freeDrop

                    anchors.fill: parent
                    onDropped: map.dropTile(null)
                }
            }
        }
    }

    // The workspace a drop would go to.
    Rectangle {
        visible: mapDrop.containsDrag
        anchors.fill: parent
        anchors.margins: -5
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
    }

    // The layout button, showing the workspace's layout, half over the map's
    // edge toward the screen's middle; dragging it drags the workspace.
    Rectangle {
        id: layoutButton

        readonly property string edge: map.bar.edge
        // The bar's window holds this much past the map (ShellBar.qml).
        readonly property int reach: map.bar.buttonReach

        visible: map.windows.length >= 2 && (hover.hovered || buttonHover.hovered) || map.menuOpen
        x: edge === "Left" ? map.width - width + reach : edge === "Right" ? -reach : (map.width - width) / 2
        y: edge === "Bottom" ? -reach : edge === "Top" ? map.height - height + reach : (map.height - height) / 2
        width: 32
        height: 18
        radius: 9
        // The demo's popover glass, white under the pointer.
        border.color: Theme.popoverRing
        gradient: Gradient {
            GradientStop { position: 0; color: buttonHover.hovered ? Theme.surface : Theme.popoverTop }
            GradientStop { position: 1; color: buttonHover.hovered ? Theme.surface : Theme.popoverBottom }
        }

        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.MoveAction
        Drag.onDragFinished: Dragging.clear()

        Icon {
            anchors.centerIn: parent
            height: 12
            gridWidth: 12
            gridHeight: 12
            strokeWidth: 1.1
            color: buttonHover.hovered ? Theme.ink : Theme.inkSoft
            strokes: "M1 1h10v10H1z" + Layouts.byId(Compositor.layoutOf(map.modelData.id)).icon
        }

        // Its click is its own (map.onButton).
        Press {
            name: qsTr("Layout of workspace %1").arg(map.modelData.id)
            onActivated: map.toggleMenu()
        }
        HoverHandler {
            id: buttonHover
            cursorShape: Qt.PointingHandCursor
            // The picture under the pointer while dragging is the map; it is
            // taken now, since taking it is not instant.
            onHoveredChanged: {
                if (hovered)
                    map.grabToImage(result => layoutButton.Drag.imageSource = result.url);
            }
        }
        DragHandler {
            target: null
            onActiveChanged: {
                if (active) {
                    Shell.close();
                    Dragging.workspace = map.modelData.id;
                    layoutButton.Drag.active = true;
                }
            }
        }
    }
}
