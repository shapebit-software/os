// A menu that opens under its button. Each entry of `entries` has a `text`,
// a `run` function, and optionally `initials` (shown as an avatar) or
// `checked`. Escape closes it; the screen closes it on a click elsewhere.
pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: menu

    property var entries: []
    property bool open: false
    // Gets the keyboard focus back when the menu closes.
    property Item returnFocus

    function toggle() {
        open = !open
        if (open)
            rows.itemAt(0).forceActiveFocus()
    }

    visible: open
    z: 2
    width: column.width + 2
    height: column.height + 2
    color: Style.panel
    border.color: Style.border
    onOpenChanged: if (!open && returnFocus) returnFocus.forceActiveFocus()

    Column {
        id: column
        // The menu is as wide as it and its border: not mirrored.
        x: 1
        y: 1

        Repeater {
            id: rows
            model: menu.entries

            Rectangle {
                id: row

                required property var modelData

                function run() {
                    menu.open = false
                    modelData.run()
                }

                width: Math.max(180 * Style.unit, label.implicitWidth + 64 * Style.unit)
                height: 38 * Style.unit
                color: area.containsMouse || activeFocus ? Style.hover : "transparent"
                activeFocusOnTab: true
                Accessible.role: Accessible.MenuItem
                Accessible.name: row.modelData.text
                Accessible.checkable: row.modelData.checked !== undefined
                Accessible.checked: row.modelData.checked === true
                Accessible.onPressAction: run()
                Keys.onEscapePressed: menu.open = false
                Keys.onReturnPressed: run()
                Keys.onEnterPressed: run()
                Keys.onSpacePressed: run()
                Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()

                Avatar {
                    id: avatar
                    visible: row.modelData.initials !== undefined
                    anchors.left: parent.left
                    anchors.leftMargin: 10 * Style.unit
                    anchors.verticalCenter: parent.verticalCenter
                    size: 24 * Style.unit
                    initials: row.modelData.initials ?? ""
                }
                Text {
                    id: label
                    anchors.left: parent.left
                    anchors.leftMargin: (avatar.visible ? 44 : 14) * Style.unit
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.text
                    color: Style.text
                    font.family: Style.font
                    font.pixelSize: 14 * Style.unit
                }
                Icon {
                    visible: row.modelData.checked === true
                    anchors.right: parent.right
                    anchors.rightMargin: 12 * Style.unit
                    anchors.verticalCenter: parent.verticalCenter
                    size: 16 * Style.unit
                    path: "M5 12l5 5 9-10"
                }
                MouseArea {
                    id: area
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.run()
                }
            }
        }
    }
}
