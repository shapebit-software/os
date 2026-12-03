// The on-screen keyboard (Settings > Accessibility, Super+K), along the
// bottom of the screen that had the keyboard when it opened, the windows
// moved up above it. It never takes the keyboard itself, so what a key types
// goes to the window that has it, through wtype (keyboard.js). Shift, Ctrl,
// and Alt hold for the next key, as sticky keys do; Shift pressed twice holds
// until pressed again. Each key is a button, so a dwell click, a touch, or a
// screen reader presses it as well as the pointer.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.controls
import qs.services
import qs.accessibility
import "keyboard.js" as Keys

PanelWindow {
    id: board

    required property ShellScreen modelData

    // The screen it opened on, kept while it is open.
    property string openOn
    property string layer: "letters"
    property var mods: ({ shift: false, ctrl: false, alt: false, logo: false })
    property bool shiftLock
    readonly property real unit: Math.min(64, (modelData.width - 24) / 13)

    screen: modelData
    visible: AccessibilitySettings.onScreenKeyboard && openOn === modelData.name
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "keyboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { bottom: true; left: true; right: true }
    implicitHeight: rows.height + 20
    exclusiveZone: implicitHeight

    Connections {
        target: AccessibilitySettings

        function onOnScreenKeyboardChanged() {
            if (AccessibilitySettings.onScreenKeyboard)
                board.openOn = Shortcuts.focused || Shell.primaryScreen;
        }
    }
    Component.onCompleted: if (AccessibilitySettings.onScreenKeyboard)
        openOn = Shortcuts.focused || Shell.primaryScreen

    function press(k: var) {
        if (k.layer) {
            layer = k.layer;
            return;
        }
        if (k.mod) {
            if (k.mod === "shift" && mods.shift && !shiftLock) {
                shiftLock = true;
                return;
            }
            if (k.mod === "shift")
                shiftLock = false;
            mods = Object.assign({}, mods, { [k.mod]: !mods[k.mod] });
            return;
        }
        const command = Keys.command(k, mods);
        if (command)
            Quickshell.execDetached(command);
        mods = { shift: shiftLock, ctrl: false, alt: false, logo: false };
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.background
        border.color: Theme.line

        Accessible.role: Accessible.Grouping
        Accessible.name: "On-screen keyboard"
    }

    Column {
        id: rows

        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        spacing: 6

        Repeater {
            model: Keys.layers[board.layer]

            Row {
                id: line

                required property var modelData

                anchors.horizontalCenter: parent?.horizontalCenter
                spacing: 6

                Repeater {
                    model: line.modelData.length

                    Rectangle {
                        id: cap

                        required property int index
                        readonly property var k: Keys.key(line.modelData[index])
                        readonly property bool held: k.mod !== "" && board.mods[k.mod] === true

                        width: board.unit * k.width - 6
                        height: board.unit * 0.82
                        radius: Theme.rounded ? 6 : 0
                        color: held ? Theme.accent : capHover.hovered ? Theme.hoverStrong
                            : k.text ? Theme.surface : Theme.fill
                        border.color: Theme.lineStrong

                        Text {
                            anchors.centerIn: parent
                            text: Keys.shown(cap.k, board.mods.shift)
                            color: cap.held ? Theme.textOnAccent : Theme.textStrong
                            font { family: Theme.font; pixelSize: Theme.fontSize(cap.k.text ? 18 : 14); weight: Font.Medium }
                        }
                        // Shift held until pressed again.
                        Rectangle {
                            visible: cap.k.mod === "shift" && board.shiftLock
                            anchors { bottom: parent.bottom; bottomMargin: 6; horizontalCenter: parent.horizontalCenter }
                            width: 12
                            height: 2
                            color: Theme.textOnAccent
                        }
                        Press {
                            name: Keys.spoken(cap.k, board.mods.shift)
                            checkable: cap.k.mod !== ""
                            checked: cap.held
                            onActivated: board.press(cap.k)
                        }
                        HoverHandler {
                            id: capHover
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                }
            }
        }
    }

    // Hides the keyboard, in its corner.
    Rectangle {
        anchors { right: parent.right; top: parent.top; margins: 8 }
        width: 30
        height: 30
        color: closeHover.hovered ? Theme.hover : "transparent"

        Icon {
            anchors.centerIn: parent
            height: 10
            gridWidth: 8
            gridHeight: 8
            strokeWidth: 1.3
            color: Theme.textBody
            strokes: "M1 1l6 6M7 1l-6 6"
        }
        Press {
            name: "Hide the keyboard"
            onActivated: AccessibilitySettings.onScreenKeyboard = false
        }
        HoverHandler {
            id: closeHover
            cursorShape: Qt.PointingHandCursor
        }
    }
}
