// What a screen shows while the session is locked, laid out like the login
// screen: the date and the system menus along the top, and in the middle who
// is signed in and the password field.
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.account
import qs.clock
import qs.controls
import qs.language
import qs.lock
import qs.notifications
import qs.services
import qs.wallpaper

Item {
    id: surface

    // Every size, by the person's text size (Theme.textScale); "Large text"
    // in the accessibility menu makes it larger still.
    property real unit: Theme.textScale
    property bool reveal
    property string openMenu

    // The first letters of the first two words: "Alex Rivera" is "AR".
    readonly property string initials: Account.displayName.split(/\s+/).filter(word => word !== "").slice(0, 2)
        .map(word => word[0].toUpperCase()).join("")

    function power(action: string) {
        Quickshell.execDetached(["systemctl", action]);
    }

    function submit() {
        Lock.unlock(password.text);
        password.text = "";
    }

    component IconButton: Rectangle {
        id: button

        property string path
        property real iconSize: 18 * surface.unit
        property color fill: "transparent"
        // What it does, for a screen reader.
        property string name

        signal clicked()

        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: name
        Accessible.onPressAction: clicked()
        Keys.onSpacePressed: clicked()
        Keys.onReturnPressed: clicked()
        border.width: activeFocus ? 2 : 0
        border.color: Theme.accent

        implicitWidth: 30 * surface.unit
        implicitHeight: 30 * surface.unit
        color: fill.a > 0 ? fill : area.containsMouse ? Theme.nightGlass.hover : "transparent"

        Icon {
            anchors.centerIn: parent
            height: button.iconSize
            gridWidth: 24
            gridHeight: 24
            strokeWidth: 2
            capStyle: ShapePath.RoundCap
            color: Theme.nightGlass.textStrong
            strokes: button.path
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    // A menu that opens under its button.
    component Menu: Rectangle {
        id: menu

        property var entries: []

        z: 2
        width: column.width + 2
        height: column.height + 2
        color: Theme.nightGlass.surface
        border.color: Theme.nightGlass.line

        Column {
            id: column
            // The menu is as wide as it and its border: not mirrored.
            x: 1
            y: 1

            Repeater {
                model: menu.entries

                Rectangle {
                    id: row

                    required property var modelData

                    width: 180 * surface.unit
                    height: 38 * surface.unit
                    color: rowArea.containsMouse || activeFocus ? Theme.nightGlass.hover : "transparent"
                    activeFocusOnTab: true
                    Accessible.role: Accessible.MenuItem
                    Accessible.name: row.modelData.text
                    Accessible.checkable: row.modelData.checked !== undefined
                    Accessible.checked: row.modelData.checked === true
                    Accessible.onPressAction: run()
                    Keys.onSpacePressed: run()
                    Keys.onReturnPressed: run()
                    Keys.onEscapePressed: surface.openMenu = ""

                    function run() {
                        surface.openMenu = "";
                        row.modelData.run();
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 14 * surface.unit
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.text
                        color: Theme.nightGlass.textStrong
                        font { family: Theme.font; pixelSize: 14 * surface.unit }
                    }
                    Text {
                        visible: row.modelData.checked === true
                        anchors { right: parent.right; rightMargin: 12 * surface.unit; verticalCenter: parent.verticalCenter }
                        text: "✓"
                        color: Theme.nightGlass.textStrong
                        font { family: Theme.font; pixelSize: 14 * surface.unit }
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: row.run()
                    }
                }
            }
        }
    }

    Backdrop {
        anchors.fill: parent
    }

    // The click that closes an open menu.
    // Pointer only: Escape in the menu, or its button again, closes it.
    MouseArea {
        anchors.fill: parent
        z: 1
        visible: surface.openMenu !== ""
        onClicked: surface.openMenu = ""
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Row {
        anchors.left: parent.left
        anchors.leftMargin: 14 * surface.unit
        height: 44 * surface.unit
        spacing: 8 * surface.unit

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.locale().toString(clock.date, "ddd d MMM")
            color: Theme.nightGlass.textMuted
            font { family: Theme.font; pixelSize: 13 * surface.unit }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(clock.date, Time.timePattern)
            color: Theme.nightGlass.textStrong
            font { family: Theme.font; pixelSize: 13 * surface.unit; weight: Font.DemiBold }
        }
        // How many notifications wait, never what they say.
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifications.all.length > 0
            text: Notifications.all.length === 1 ? "· 1 notification" : `· ${Notifications.all.length} notifications`
            color: Theme.nightGlass.textMuted
            font { family: Theme.font; pixelSize: 13 * surface.unit }
        }
    }

    IconButton {
        id: powerButton
        name: qsTr("Power")
        anchors { right: parent.right; rightMargin: 12 * surface.unit }
        y: 7 * surface.unit
        path: "M12 3v9M6.3 6.3a8 8 0 1 0 11.4 0"
        onClicked: surface.openMenu = surface.openMenu === "power" ? "" : "power"
    }
    Menu {
        visible: surface.openMenu === "power"
        anchors { right: powerButton.right; top: powerButton.bottom; topMargin: 4 * surface.unit }
        entries: [
            { text: qsTr("Suspend"), run: () => surface.power("suspend") },
            { text: qsTr("Restart"), run: () => surface.power("reboot") },
            { text: qsTr("Shut down"), run: () => surface.power("poweroff") }
        ]
    }
    // The input language.
    Item {
        id: language
        anchors { right: powerButton.left; rightMargin: 10 * surface.unit; verticalCenter: powerButton.verticalCenter }
        width: 22 * surface.unit
        height: width

        Icon {
            anchors.fill: parent
            gridWidth: 24
            gridHeight: 24
            strokeWidth: 2
            capStyle: ShapePath.RoundCap
            color: Theme.nightGlass.textStrong
            strokes: "M4 3h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-9l-4 4v-4H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"
        }
        Text {
            x: (parent.width - width) / 2
            y: parent.height * 0.395 - height / 2
            text: Keyboard.code.substring(0, 2).toUpperCase()
            color: Theme.nightGlass.textStrong
            font { family: Theme.font; pixelSize: 8 * surface.unit; weight: Font.Bold }
        }
    }
    IconButton {
        id: accessibilityButton
        name: qsTr("Accessibility")
        anchors { right: language.left; rightMargin: 8 * surface.unit; verticalCenter: powerButton.verticalCenter }
        path: "M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20zM12 6.6a.6.6 0 1 0 0 1.2a.6.6 0 1 0 0-1.2z"
            + "M7.5 10.2l4.5 1l4.5-1M12 11.2v3.3l-2.3 3.6M12 14.5l2.3 3.6"
        onClicked: surface.openMenu = surface.openMenu === "accessibility" ? "" : "accessibility"
    }
    Menu {
        visible: surface.openMenu === "accessibility"
        anchors { right: accessibilityButton.right; top: accessibilityButton.bottom; topMargin: 4 * surface.unit }
        // Large text, and the accessibility extension's switches, where it is.
        entries: [{ text: qsTr("Large text"), checked: surface.unit > Theme.textScale,
                    run: () => surface.unit = surface.unit > Theme.textScale ? Theme.textScale : Theme.textScale * 1.25 },
                  ...(Extensions.provided("accessibility-switches") ?? [])]
    }

    Avatar {
        id: avatar
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: -94 * surface.unit }
        width: 100 * surface.unit
        height: width
        round: true
        letters: surface.initials
        lettersScale: 0.34
        border { color: Theme.sheen(0.25); width: Math.max(1, width / 40) }
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: avatar.verticalCenter; verticalCenterOffset: 82 * surface.unit }
        text: Account.displayName
        color: Theme.nightGlass.textStrong
        font { family: Theme.font; pixelSize: 20 * surface.unit; weight: Font.DemiBold }
    }

    // The password field, with its button.
    Rectangle {
        id: field

        anchors { verticalCenter: avatar.verticalCenter; verticalCenterOffset: 144 * surface.unit; left: parent.horizontalCenter; leftMargin: -173 * surface.unit }
        width: 299 * surface.unit
        height: 44 * surface.unit
        color: Theme.nightGlass.surfaceSunken
        border.color: Lock.messageIsError ? Theme.nightGlass.danger : Theme.nightGlass.line
        opacity: Lock.checking ? 0.6 : 1

        TextInput {
            id: password

            anchors { left: parent.left; right: parent.right; leftMargin: 14 * surface.unit; rightMargin: 44 * surface.unit; verticalCenter: parent.verticalCenter }
            echoMode: surface.reveal ? TextInput.Normal : TextInput.Password
            passwordCharacter: "●"
            enabled: !Lock.checking
            focus: true
            color: Theme.nightGlass.textStrong
            selectionColor: Theme.accent
            font { family: Theme.font; pixelSize: 15 * surface.unit }
            clip: true
            onAccepted: surface.submit()

            Text {
                visible: !password.text
                text: Lock.checking ? "Checking…" : "Password"
                color: Theme.nightGlass.textMuted
                font: password.font
            }
        }
        // Shows or hides the typed password.
        IconButton {
            anchors { right: parent.right; rightMargin: 7 * surface.unit; verticalCenter: parent.verticalCenter }
            iconSize: 16 * surface.unit
            name: surface.reveal ? qsTr("Hide password") : qsTr("Show password")
            path: "M2 12s3.6-7 10-7s10 7 10 7s-3.6 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6z"
                + (surface.reveal ? "M4 4l16 16" : "")
            onClicked: surface.reveal = !surface.reveal
        }
    }
    IconButton {
        anchors { left: field.right; verticalCenter: field.verticalCenter }
        name: qsTr("Unlock")
        width: 47 * surface.unit
        height: field.height
        fill: Theme.accent
        opacity: Lock.checking ? 0.6 : 1
        path: "M5 12h14M13 6l6 6l-6 6"
        onClicked: surface.submit()
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: field.bottom; topMargin: 12 * surface.unit }
        text: Lock.message
        color: Lock.messageIsError ? Theme.nightGlass.danger : Theme.nightGlass.textMuted
        font { family: Theme.font; pixelSize: 13 * surface.unit }
    }

    // A screen that is shown takes the keyboard for the field.
    Component.onCompleted: password.forceActiveFocus()
}
