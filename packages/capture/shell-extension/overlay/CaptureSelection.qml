// What the capture overlay picks (CaptureWindow.qml), over its whole screen:
// the screen dimmed around what is lit; drawing or moving the selection, or
// clicking a window; the edge of what is lit, the corners that resize a
// selection, and its size in pixels; and, until something is picked, what to
// do, in the middle. What it picks is the screen's: not mirrored.
pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "selection.js" as Selection
import qs.capture

Item {
    id: selection

    required property CaptureWindow window
    readonly property rect lit: window.lit

    // The dimmed screen around what is lit; under the compositor's blur
    // threshold for the overlay's namespace, so it stays sharp
    // (compositor/hyprland.lua).
    Repeater {
        model: [
            Qt.rect(0, 0, selection.width, selection.lit.y),
            Qt.rect(0, selection.lit.y + selection.lit.height, selection.width, selection.height - selection.lit.y - selection.lit.height),
            Qt.rect(0, selection.lit.y, selection.lit.x, selection.lit.height),
            Qt.rect(selection.lit.x + selection.lit.width, selection.lit.y, selection.width - selection.lit.x - selection.lit.width, selection.lit.height),
        ]

        Rectangle {
            required property rect modelData

            x: modelData.x
            y: modelData.y
            width: Math.max(0, modelData.width)
            height: Math.max(0, modelData.height)
            color: Theme.scrim(0.45)
        }
    }

    // Picking: drawing or moving the selection, or a window.
    // Pointer only: the capture's shortcuts take a window or the whole screen
    // (Alt+Print, Super+Print), and Enter takes what is picked.
    MouseArea {
        id: picker

        property point start
        property rect from
        // "draw", "move", or none.
        property string dragging
        readonly property bool overPicked: Selection.inside(selection.window.picked, mouseX, mouseY)

        anchors.fill: parent
        visible: !selection.window.marking && selection.window.picks
        hoverEnabled: true
        cursorShape: Capture.mode === "Window" ? Qt.PointingHandCursor
            : Capture.mode === "Screen" ? Qt.ArrowCursor
            : dragging === "move" || overPicked && dragging === "" ? Qt.SizeAllCursor
            : Qt.CrossCursor

        onPressed: mouse => {
            const window = selection.window;
            if (window.onBar(Qt.point(mouse.x, mouse.y)) || Capture.mode === "Screen") {
                mouse.accepted = false;
                return;
            }
            if (Capture.mode === "Window") {
                const at = Selection.windowAt(window.windows, mouse.x, mouse.y);
                window.picked = at?.rect ?? Qt.rect(0, 0, 0, 0);
                window.pickedWindow = at?.address ?? "";
                return;
            }
            start = Qt.point(mouse.x, mouse.y);
            from = window.picked;
            dragging = overPicked ? "move" : "draw";
            if (dragging === "draw")
                window.picked = Qt.rect(mouse.x, mouse.y, 0, 0);
        }
        onPositionChanged: mouse => {
            const window = selection.window;
            if (dragging === "draw")
                window.picked = Selection.drawn(start, mouse.x, mouse.y);
            else if (dragging === "move")
                window.picked = Selection.bounded(Qt.rect(from.x + mouse.x - start.x, from.y + mouse.y - start.y, from.width, from.height),
                    selection.width, selection.height);
            else if (Capture.mode === "Window")
                window.hovered = Selection.windowAt(window.windows, mouse.x, mouse.y)?.rect ?? Qt.rect(0, 0, 0, 0);
        }
        onReleased: {
            const window = selection.window;
            if (dragging === "draw" && !Selection.big(window.picked))
                window.picked = from;
            dragging = "";
            if (Capture.mode === "Area")
                Capture.lastArea = window.picked;
        }
    }

    // The edge of what is lit: thicker, in the accent, around a window clicked.
    Rectangle {
        readonly property bool chosen: Capture.mode === "Window" && selection.window.picked.width > 0

        x: selection.lit.x - 1
        y: selection.lit.y - 1
        width: selection.lit.width + 2
        height: selection.lit.height + 2
        visible: selection.lit.width > 0 && !selection.window.marking && Capture.mode !== "Screen"
        color: "transparent"
        border.color: chosen ? Theme.accent : Theme.textOnDark
        border.width: chosen ? 3 : 1.5
    }

    // The corners that resize a selection; the opposite corner stays where
    // it is.
    Repeater {
        model: Capture.mode === "Area" && selection.window.picks && selection.window.picked.width > 0 && !selection.window.marking
            ? [[0, 0], [1, 0], [0, 1], [1, 1]] : []

        Rectangle {
            id: handle

            required property var modelData
            property rect from
            property point start

            x: selection.window.picked.x + modelData[0] * selection.window.picked.width - width / 2
            y: selection.window.picked.y + modelData[1] * selection.window.picked.height - height / 2
            width: 12
            height: 12
            radius: 6
            color: Theme.textOnDark
            border.color: Theme.shadow(0.25)

            // Pointer only: the selection keeps its corners otherwise; Enter takes it.
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: handle.modelData[0] === handle.modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor

                onPressed: mouse => {
                    handle.from = selection.window.picked;
                    handle.start = mapToItem(null, mouse.x, mouse.y);
                }
                onPositionChanged: mouse => {
                    const at = mapToItem(null, mouse.x, mouse.y);
                    selection.window.picked = Selection.resized(handle.from, handle.modelData, at.x - handle.start.x, at.y - handle.start.y);
                }
                onReleased: Capture.lastArea = selection.window.picked
            }
        }
    }

    // Its size in pixels, below it if there is room above the panel.
    Rectangle {
        readonly property bool below: selection.lit.y + selection.lit.height + height + 12 < selection.window.bar.y - 8

        visible: selection.lit.width > 0 && !selection.window.marking
        x: Math.min(selection.width - width - 8, Math.max(8, selection.lit.x + (selection.lit.width - width) / 2))
        y: below ? selection.lit.y + selection.lit.height + 10 : Math.max(8, selection.lit.y + 10)
        width: size.width + 16
        height: 22
        color: Theme.scrim(0.7)

        Text {
            id: size
            anchors.centerIn: parent
            text: `${Math.round(selection.lit.width * selection.window.pixels)} × ${Math.round(selection.lit.height * selection.window.pixels)}`
            color: Theme.textOnDark
            font { family: Theme.mono; pixelSize: Theme.fontSize(11) }
        }
    }

    // What to do first, in the middle of the screen, until it is done.
    Text {
        anchors.centerIn: parent
        visible: !selection.window.marking && selection.window.picks && !selection.window.ready && !picker.dragging
            && !(Capture.mode === "Window" && selection.window.hovered.width > 0)
        text: Capture.mode === "Window" ? (selection.window.sharing ? qsTr("Click a window to share") : qsTr("Click a window"))
            : selection.window.sharing ? qsTr("Drag to select an area to share") : qsTr("Drag to select an area")
        color: Theme.textOnDark
        style: Text.Raised
        styleColor: Theme.shadow(0.4)
        font { family: Theme.font; pixelSize: Theme.fontSize(15); weight: Font.Medium }
    }
}
