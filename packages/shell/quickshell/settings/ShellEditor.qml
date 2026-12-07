// The bars' layout in Settings > Bars, as in the demo: a small screen with
// the wallpaper and the bars on their edges, each with its start, center,
// and end; below it, what can be done with the selected item; and below
// that the hidden items, on neither bar. Settings > Bars lists the selected
// item's options after it (Shell.optionsOf).
//
// An item dragged onto a bar's start, center, or end moves to where the line
// between items shows (Shell.move); dragged onto the hidden items, it leaves
// the bars. A click selects an item: buttons move it one place earlier or
// later, past the edge of the items aligned with it to the next ones
// (Shell.step), make a button on a bar deep enough full or half size, and
// hide or show it. The system menu cannot be hidden.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.controls
import qs.services

Item {
    id: editor

    // The item being dragged, by id, and where it is over: a bar's start,
    // center, or end as "bar align", or "hidden"; and at which index of those
    // items it would land.
    property string dragged
    property string over
    property int at: -1
    // The selected item, by id, whose options Settings > Bars lists below
    // (Shell.editing), and where it is (Shell.find).
    readonly property string selected: Shell.editing
    readonly property var place: selected ? Shell.find(selected) : null

    // The tiles' sizes: a full one, and a half one, two across the bar.
    readonly property int tileSize: 28
    readonly property int halfSize: (tileSize - 3) / 2

    // The items' pictures: icons on the demo's grid, or text
    // (Extensions.items).
    readonly property var icons: {
        const icons = {};
        for (const [name, item] of Object.entries(Extensions.items))
            icons[name] = item.icon;
        return icons;
    }

    height: hidden.y + hidden.height

    // An item: its picture on glass, outlined while selected; a click
    // selects it, or clears the selection, and it drags itself.
    component Tile: Rectangle {
        id: tile

        required property string modelData
        property bool half
        // On a bar along a side.
        property bool vertical

        objectName: "tile"
        implicitWidth: half ? editor.halfSize : Math.max(editor.tileSize, content.width + 12)
        implicitHeight: half ? editor.halfSize : Math.max(editor.tileSize, content.height + 12)
        color: Theme.sheen(0.14)
        border.width: editor.selected === modelData ? 2 : 0
        border.color: Theme.accent
        opacity: editor.dragged === modelData ? 0.35 : 1

        // Its icon, or else its sample: a text, such as the clock's time, or
        // a Component, such as the workspaces' squares (Extension.qml).
        Item {
            id: content

            readonly property var sample: Extensions.items[tile.modelData]?.sample ?? ""
            readonly property bool drawn: typeof sample === "object" && sample !== null

            anchors.centerIn: parent
            width: drawn ? drawing.width : text.visible ? text.width : icon.width
            height: drawn ? drawing.height : icon.height

            Icon {
                id: icon
                visible: editor.icons[tile.modelData] !== undefined
                height: tile.half ? 9 : 14
                color: Theme.textBright
                strokeWidth: 1.5
                strokes: editor.icons[tile.modelData] ?? ""
            }
            Text {
                id: text
                anchors.centerIn: parent
                visible: !icon.visible && !content.drawn
                text: content.drawn ? "" : content.sample || (Shell.items[tile.modelData] ?? "").slice(0, 2)
                color: Theme.textBright
                font {
                    family: Theme.font
                    pixelSize: tile.half ? 7.5 : 10.5
                    weight: Font.DemiBold
                }
            }
            Loader {
                id: drawing
                anchors.centerIn: parent
                active: content.drawn
                sourceComponent: content.drawn ? content.sample : null
            }
        }

        Press {
            name: Shell.items[tile.modelData] ?? tile.modelData
            checkable: true
            checked: editor.selected === tile.modelData
            onActivated: Shell.editing = editor.selected === tile.modelData ? "" : tile.modelData
        }
        DragHandler {
            target: null
            cursorShape: Qt.ClosedHandCursor
            onActiveChanged: {
                if (active) {
                    editor.dragged = tile.modelData;
                    Shell.editing = tile.modelData;
                    ghost.Drag.active = true;
                } else {
                    ghost.Drag.drop();
                    ghost.Drag.active = false;
                    editor.dragged = "";
                    editor.over = "";
                }
            }
            onCentroidChanged: {
                const at = tile.mapToItem(editor, centroid.position.x, centroid.position.y);
                ghost.x = at.x - ghost.width / 2;
                ghost.y = at.y - ghost.height / 2;
            }
        }
        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }
    }

    Item {
        id: screen

        // Taller with a bar on a side, so that its items fit along it.
        readonly property bool side: Shell.barNames.some(b => ["Left", "Right"].includes(Shell.edgeOf(b)))

        width: parent.width
        height: Math.round(width * (side ? 3 / 4 : 9 / 16))
        clip: true

        // The wallpaper, if an extension provides it.
        Rectangle {
            anchors.fill: parent
            color: Theme.night
        }
        Loader {
            anchors.fill: parent
            sourceComponent: Extensions.provided("backdrop")
        }

        Repeater {
            model: Shell.barNames

            Rectangle {
                id: bar

                required property string modelData
                readonly property string edge: Shell.edgeOf(modelData)
                // The edges of the other bars, whose ends this one stops short of.
                readonly property list<string> otherEdges: Shell.barNames.filter(b => b !== modelData).map(b => Shell.edgeOf(b))
                readonly property bool vertical: edge === "Left" || edge === "Right"
                readonly property int depth: editor.tileSize + 10
                readonly property int inset: 6

                // On its edge of the screen: not mirrored.
                x: edge === "Right" ? screen.width - inset - width : inset
                y: edge === "Bottom" ? screen.height - inset - height
                    : vertical && otherEdges.includes("Top") ? depth + 2 * inset : inset
                width: vertical ? depth : screen.width - 2 * inset
                height: !vertical ? depth
                    : screen.height - 2 * inset - (otherEdges.includes("Top") ? depth + inset : 0)
                        - (otherEdges.includes("Bottom") ? depth + inset : 0)
                color: Theme.glass(0.55)

                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 4
                    flow: bar.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                    rowSpacing: 6
                    columnSpacing: 6

                    Repeater {
                        model: Shell.aligns

                        // The items a bar aligns at its start, center, or end: a dashed outline, solid under a dragged
                        // item, with a line where it would land.
                        Rectangle {
                            id: aligned

                            required property string modelData
                            readonly property string key: `${bar.modelData} ${modelData}`
                            // Where the line stands along the bar, in its
                            // coordinates.
                            property real mark

                            // The index the dragged item would land at, by
                            // how many tiles' middles are before the pointer,
                            // and the line after the last of them; before in
                            // reading order, from the right in a language
                            // written right to left.
                            function aim(x: real, y: real) {
                                const back = !bar.vertical && aligned.LayoutMirroring.enabled;
                                const length = bar.vertical ? aligned.height : aligned.width;
                                const read = (at, size) => back ? length - at - size : at;
                                const along = read(bar.vertical ? y : x, 0);
                                let count = 0;
                                let end = -1;
                                let start = -1;
                                for (const slot of inner.children)
                                    for (const tile of slot.children ?? []) {
                                        if (tile.objectName !== "tile")
                                            continue;
                                        const box = tile.mapToItem(aligned, 0, 0, tile.width, tile.height);
                                        const size = bar.vertical ? box.height : box.width;
                                        const from = read(bar.vertical ? box.y : box.x, size);
                                        if (start < 0 || from < start)
                                            start = from;
                                        if (from + size / 2 < along) {
                                            count += 1;
                                            end = Math.max(end, from + size);
                                        }
                                    }
                                editor.at = count;
                                const first = bar.vertical ? inner.y : read(inner.x, inner.width);
                                mark = read(end >= 0 ? end + 1.5 : start >= 0 ? start - 1.5 : first - 1.5, 0);
                            }

                            // A third of the bar, or as long as its items.
                            readonly property real length: (bar.vertical ? inner.implicitHeight : inner.implicitWidth) + 6
                            readonly property real share: ((bar.vertical ? bar.height : bar.width) - 20) / 3

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumWidth: bar.vertical ? 0 : length
                            Layout.minimumHeight: bar.vertical ? length : 0
                            Layout.preferredWidth: bar.vertical ? -1 : Math.max(length, share)
                            Layout.preferredHeight: bar.vertical ? Math.max(length, share) : -1
                            color: editor.over === key ? Theme.sheen(0.1) : "transparent"
                            border.width: 1
                            border.color: editor.over === key ? Theme.sheen(0.85)
                                : Theme.sheen(editor.dragged ? 0.45 : 0.16)

                            DropArea {
                                anchors.fill: parent
                                onEntered: drag => {
                                    editor.over = aligned.key;
                                    aligned.aim(drag.x, drag.y);
                                }
                                onPositionChanged: drag => aligned.aim(drag.x, drag.y)
                                onExited: {
                                    if (editor.over === aligned.key)
                                        editor.over = "";
                                }
                                onDropped: Shell.move(editor.dragged, bar.modelData, aligned.modelData, editor.at)
                            }

                            GridLayout {
                                id: inner

                                // As on the bar (ShellBar.qml).
                                x: bar.vertical ? (parent.width - width) / 2 : Mirror.x(inner,
                                    aligned.modelData === "start" ? 3 : aligned.modelData === "end" ? parent.width - width - 3 : (parent.width - width) / 2)
                                y: !bar.vertical ? (parent.height - height) / 2
                                    : aligned.modelData === "start" ? 3 : aligned.modelData === "end" ? parent.height - height - 3 : (parent.height - height) / 2
                                flow: bar.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                                rowSpacing: 3
                                columnSpacing: 3

                                // Slots as on the bar: two half-size items
                                // across it share one.
                                Repeater {
                                    model: Shell.slots(bar.modelData, aligned.modelData)

                                    GridLayout {
                                        id: slot

                                        required property var modelData

                                        flow: bar.vertical ? GridLayout.LeftToRight : GridLayout.TopToBottom
                                        rowSpacing: 3
                                        columnSpacing: 3

                                        Repeater {
                                            model: slot.modelData

                                            Tile {
                                                half: Shell.isHalf(modelData)
                                                vertical: bar.vertical
                                                Layout.preferredWidth: implicitWidth
                                                Layout.preferredHeight: implicitHeight
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: editor.over === aligned.key && editor.dragged !== ""
                                // Where aim() puts it: not mirrored.
                                x: bar.vertical ? 3 : aligned.mark - 1
                                y: bar.vertical ? aligned.mark - 1 : 3
                                width: bar.vertical ? aligned.width - 6 : 2
                                height: bar.vertical ? 2 : aligned.height - 6
                                color: Theme.accent
                            }
                        }
                    }
                }
            }
        }
    }

    // What can be done with the selected item, or how to select one.
    Item {
        id: details

        readonly property bool shown: editor.place !== null
        readonly property bool hiddenItem: shown && editor.place.bar === ""

        y: screen.height + 8
        width: parent.width
        height: 34

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !details.shown
            text: qsTr("Click an item to move it, resize it, or hide it")
            color: Theme.textSoft
            font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: details.shown
            width: parent.width - actions.width - 12
            text: Shell.items[editor.selected] ?? ""
            elide: Text.ElideRight
            color: Theme.textStrong
            font { family: Theme.font; pixelSize: Theme.fontSize(13); weight: Font.DemiBold }
        }
        Row {
            id: actions

            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: details.shown
            spacing: 8

            // One place along the bar: left and right, or up and down.
            SettingsChoice {
                readonly property bool vertical: ["Left", "Right"].includes(Shell.edgeOf(editor.place?.bar || Shell.barNames[0]))

                visible: !details.hiddenItem
                options: [[vertical ? qsTr("Move up") : qsTr("Move left"), -1], [vertical ? qsTr("Move down") : qsTr("Move right"), 1]]
                onPicked: delta => Shell.step(editor.selected, delta)
            }
            SettingsChoice {
                visible: !!editor.place?.bar && Shell.halves(editor.place.bar) && Shell.canHalve(editor.selected)
                options: [[qsTr("Full size"), false], [qsTr("Half size"), true]]
                selected: Shell.isHalf(editor.selected)
                onPicked: half => Shell.setHalf(editor.selected, half)
            }
            SettingsChoice {
                visible: details.hiddenItem || Shell.canHide(editor.selected)
                options: [details.hiddenItem ? "Show" : "Hide"]
                onPicked: {
                    if (details.hiddenItem)
                        Shell.show(editor.selected);
                    else
                        Shell.move(editor.selected, "", "", -1);
                }
            }
        }
    }

    // The hidden items: a dashed outline, solid under a dragged item that
    // can be hidden.
    Rectangle {
        id: hidden

        readonly property bool target: editor.dragged !== "" && Shell.canHide(editor.dragged)

        y: details.y + details.height + 8
        width: parent.width
        height: Math.max(46, items.height + 16)
        color: Theme.glass(editor.over === "hidden" && target ? 0.92 : 0.8)
        border.width: 1
        border.color: editor.over === "hidden" && target ? Theme.sheen(0.85)
            : Theme.sheen(target ? 0.45 : 0.16)

        DropArea {
            anchors.fill: parent
            onEntered: editor.over = "hidden"
            onExited: {
                if (editor.over === "hidden")
                    editor.over = "";
            }
            onDropped: Shell.move(editor.dragged, "", "", -1)
        }

        Text {
            anchors.centerIn: parent
            visible: Shell.hidden.length === 0
            text: qsTr("Drag items here to hide them")
            color: Theme.sheen(0.6)
            font { family: Theme.font; pixelSize: Theme.fontSize(11) }
        }
        Flow {
            id: items

            // As wide as its parent less its margins: not mirrored.
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 4

            Repeater {
                model: Shell.hidden

                Tile {}
            }
        }
    }

    // What follows the pointer while dragging.
    Rectangle {
        id: ghost

        visible: editor.dragged !== ""
        width: editor.tileSize
        height: editor.tileSize
        color: Theme.sheen(0.3)
        border.color: Theme.sheen(0.8)
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
    }
}
