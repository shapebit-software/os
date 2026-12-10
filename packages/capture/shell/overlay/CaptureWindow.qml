// The capture overlay's window over one screen: what is picked, which its
// parts show and change, and the keys. Its parts: what is picked and the
// dimmed screen around it (CaptureSelection.qml); the screenshot for markup
// (CaptureMarkup.qml); the voice or the camera, for their recordings
// (CapturePreview.qml); the capture panel (CapturePanel.qml), or the markup
// bar (CaptureMarkupBar.qml); and Cancel on the panel's corner.
//
// Enter captures, or saves during markup; Escape cancels; during markup,
// Delete removes what is chosen, Ctrl+Z undoes, Ctrl+Shift+Z or Ctrl+Y redoes,
// and Ctrl+C copies. What it picks is the screen's, and so it stays as it is
// in every language: not mirrored.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.controls
import qs.services
import "selection.js" as Selection
import qs.capture

PanelWindow {
    id: window

    // The screen it is for: `screen` follows this, and changes as it shows.
    required property ShellScreen display
    readonly property bool marking: Capture.stage === "markup"
    readonly property bool portal: Capture.request !== null
    readonly property bool sharing: SharePicker.asking
    // What is picked: the selection drawn, the window clicked, by its
    // address too, or the screen; and what lights up: that, or the
    // window under the pointer.
    property rect picked
    property string pickedWindow
    property rect hovered
    readonly property rect lit: Selection.lit(marking, Capture.area, picks, Capture.mode, whole, picked, hovered)
    // Whether a part of the screen is picked: not for the voice or the camera.
    readonly property bool picks: sharing || Capture.picks
    readonly property bool ready: !picks ? Capture.kind !== "Camera" || Capture.hasCamera
        : Selection.big(picked) || Capture.mode === "Screen"
    // The windows on the screen's workspace: their addresses, and where
    // they are in its coordinates.
    readonly property list<var> windows: Hyprland.toplevels.values
        .filter(t => t.workspace?.active && t.monitor?.name === display.name && t.lastIpcObject.at)
        .map(t => {
            const ipc = t.lastIpcObject;
            return {
                address: t.address,
                rect: Qt.rect(ipc.at[0] - display.x, ipc.at[1] - display.y, ipc.size[0], ipc.size[1]),
            };
        })
    readonly property rect whole: Qt.rect(0, 0, width, height)
    readonly property real pixels: display.devicePixelRatio ?? 1
    // The panel shown, which Cancel sits on, and whose clicks are its own.
    readonly property Item bar: marking ? markupBar : panel

    screen: display
    visible: Capture.screen === display && (Capture.stage === "select" || marking)
    color: "transparent"
    // The compositor shows and hides this namespace at once, so the
    // overlay is out of the capture (compositor/hyprland.lua).
    WlrLayershell.namespace: "capture"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    onVisibleChanged: {
        if (visible && !marking) {
            pickWhat(Capture.mode);
            keys.forceActiveFocus();
        }
    }
    onMarkingChanged: {
        if (marking) {
            markup.clear();
            keys.forceActiveFocus();
        }
    }

    // In Window, the focused window is picked to begin with, if it is on
    // this screen.
    function pickWhat(mode: string) {
        const focused = mode === "Window" ? windows.find(w => w.address === Hyprland.activeToplevel?.address) : null;
        Capture.mode = mode;
        picked = mode === "Area" ? Capture.lastArea : focused?.rect ?? Qt.rect(0, 0, 0, 0);
        pickedWindow = focused?.address ?? "";
        hovered = Qt.rect(0, 0, 0, 0);
    }

    function capture() {
        if (!ready)
            return;
        const area = Capture.mode === "Screen" || !picks ? whole : picked;
        if (sharing)
            SharePicker.share(display, Capture.mode, area, pickedWindow);
        else
            Capture.take(area);
    }

    // Whether a point is on the bar or Cancel, whose clicks are their own.
    function onBar(point: point): bool {
        return [bar, closer].some(i => i.visible && i.contains(i.mapFromItem(null, point.x, point.y)));
    }

    function save() {
        const path = Capture.screenshotPath();
        markup.save(path, ok => ok ? Capture.saved(path) : Capture.cancel());
    }

    function copy() {
        const path = `${Capture.runtime}/capture-copy.png`;
        markup.save(path, ok => ok ? Capture.copied(path) : Capture.cancel());
    }

    Item {
        id: keys

        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: Capture.cancel()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (window.marking)
                    window.save();
                else
                    window.capture();
            } else if (window.marking && (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace)) {
                markup.remove();
            } else if (window.marking && event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_Z && event.modifiers & Qt.ShiftModifier || event.key === Qt.Key_Y)
                    markup.redo();
                else if (event.key === Qt.Key_Z)
                    markup.undo();
                else if (event.key === Qt.Key_C)
                    window.copy();
            }
        }
    }

    // The frozen screen during markup; while picking, the live one shows
    // through.
    Image {
        anchors.fill: parent
        visible: window.marking
        source: window.marking ? "file://" + Capture.frozen : ""
        cache: false
        smooth: true
    }

    CaptureSelection {
        anchors.fill: parent
        window: window
    }

    // The screenshot for markup, where it was on the screen.
    CaptureMarkup {
        id: markup

        visible: window.marking
        x: window.lit.x
        y: window.lit.y
        width: window.lit.width
        height: window.lit.height
        source: window.marking ? Capture.frozen : ""
        screenSize: Qt.size(window.width, window.height)
        pixelRatio: window.pixels
        toolbarHit: point => window.onBar(point)
    }

    CapturePreview {
        anchors.centerIn: parent
        window: window
    }

    CapturePanel {
        id: panel
        window: window
    }

    CaptureMarkupBar {
        id: markupBar
        window: window
        markup: markup
    }

    // Cancel, on the bar's top right corner, half outside it.
    Rectangle {
        id: closer

        z: 1
        x: window.bar.x + window.bar.width - width / 2
        y: window.bar.y - height / 2
        width: 28
        height: 28
        radius: 14
        color: closeHover.hovered ? Theme.popoverBottom : Theme.popoverTop
        border.color: Theme.popoverRing

        Icon {
            anchors.centerIn: parent
            height: 10
            strokeWidth: 1.8
            capStyle: ShapePath.RoundCap
            color: Theme.ink
            strokes: "M4 4l8 8M12 4l-8 8"
        }
        Press {
            name: qsTr("Cancel")
            onActivated: Capture.cancel()
        }
        HoverHandler {
            id: closeHover
            cursorShape: Qt.PointingHandCursor
        }
        Tooltip {
            target: closer
            edge: "Bottom"
            text: qsTr("Cancel")
            hovered: closeHover.hovered
        }
    }

    NotMirrored {
        item: window.contentItem
    }
}
