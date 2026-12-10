// What a screen shows while the session is locked, laid out like the login
// screen with its parts (Greeter, packages/login): the date and the system
// menus along the top, and in the middle who is signed in and the password
// field. Lock.qml sizes and colors the parts for the person.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.account
import qs.clock
import qs.language
import qs.lock
import qs.notifications
import qs.services
import qs.wallpaper
// Last: its Avatar, not qs.account's.
import ShapeBit.Greeter

Item {
    id: surface

    function power(action: string) {
        Quickshell.execDetached(["systemctl", action]);
    }

    function submit() {
        Lock.unlock(password.text);
        password.text = "";
    }

    Backdrop {
        anchors.fill: parent
    }

    // The click that closes an open menu.
    // Pointer only: Escape in the menu, or its button again, closes it.
    MouseArea {
        anchors.fill: parent
        z: 1
        visible: powerMenu.open || accessibilityMenu.open
        onClicked: powerMenu.open = accessibilityMenu.open = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    TopLine {
        anchors.left: parent.left
        anchors.leftMargin: 14 * Style.unit
        now: clock.date
        timeFormat: Time.timePattern

        // How many notifications wait, never what they say.
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifications.all.length > 0
            text: Notifications.all.length === 1 ? "· 1 notification" : `· ${Notifications.all.length} notifications`
            color: Style.muted
            font { family: Style.font; pixelSize: 13 * Style.unit }
        }
    }

    IconButton {
        id: powerButton
        name: qsTr("Power")
        anchors { right: parent.right; rightMargin: 12 * Style.unit }
        y: 7 * Style.unit
        path: "M12 3v9M6.3 6.3a8 8 0 1 0 11.4 0"
        onClicked: powerMenu.toggle()
    }
    Menu {
        id: powerMenu
        returnFocus: password
        anchors { right: powerButton.right; top: powerButton.bottom; topMargin: 4 * Style.unit }
        entries: [
            { text: qsTr("Suspend"), run: () => surface.power("suspend") },
            { text: qsTr("Restart"), run: () => surface.power("reboot") },
            { text: qsTr("Shut down"), run: () => surface.power("poweroff") }
        ]
    }
    // The input language.
    Icon {
        id: language
        anchors { right: powerButton.left; rightMargin: 10 * Style.unit; verticalCenter: powerButton.verticalCenter }
        size: 22 * Style.unit
        path: "M4 3h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-9l-4 4v-4H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"

        Text {
            x: (parent.width - width) / 2
            y: parent.height * 0.395 - height / 2
            text: Keyboard.code.substring(0, 2).toUpperCase()
            color: Style.text
            font { family: Style.font; pixelSize: 8 * Style.unit; weight: Font.Bold }
        }
    }
    IconButton {
        id: accessibilityButton
        name: qsTr("Accessibility")
        anchors { right: language.left; rightMargin: 8 * Style.unit; verticalCenter: powerButton.verticalCenter }
        path: "M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20zM12 6.6a.6.6 0 1 0 0 1.2a.6.6 0 1 0 0-1.2z"
            + "M7.5 10.2l4.5 1l4.5-1M12 11.2v3.3l-2.3 3.6M12 14.5l2.3 3.6"
        onClicked: accessibilityMenu.toggle()
    }
    Menu {
        id: accessibilityMenu
        returnFocus: password
        anchors { right: accessibilityButton.right; top: accessibilityButton.bottom; topMargin: 4 * Style.unit }
        // Large text, and the accessibility extension's switches, where it is.
        entries: [{ text: qsTr("Large text"), checked: Lock.largeText, run: () => Lock.largeText = !Lock.largeText },
                  ...(Extensions.provided("accessibility-switches") ?? [])]
    }

    Avatar {
        id: avatar
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: -94 * Style.unit }
        initials: Names.initials(Account.displayName)
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: avatar.verticalCenter; verticalCenterOffset: 82 * Style.unit }
        text: Account.displayName
        color: Style.text
        font { family: Style.font; pixelSize: 20 * Style.unit; weight: Font.DemiBold }
    }

    PasswordField {
        id: password
        anchors { verticalCenter: avatar.verticalCenter; verticalCenterOffset: 144 * Style.unit; left: parent.horizontalCenter; leftMargin: -173 * Style.unit }
        width: 299 * Style.unit
        error: Lock.messageIsError
        enabled: !Lock.checking
        // Disabled while checking, it lost the keyboard.
        onEnabledChanged: if (enabled) forceActiveFocus()
        opacity: Lock.checking ? 0.6 : 1
        placeholderText: Lock.checking ? "Checking…" : "Password"
        showName: qsTr("Show password")
        hideName: qsTr("Hide password")
        onAccepted: surface.submit()
    }
    IconButton {
        anchors { left: password.right; verticalCenter: password.verticalCenter }
        name: qsTr("Unlock")
        width: 47 * Style.unit
        height: password.height
        fill: Style.accent
        opacity: Lock.checking ? 0.6 : 1
        path: "M5 12h14M13 6l6 6l-6 6"
        onClicked: surface.submit()
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: password.bottom; topMargin: 12 * Style.unit }
        text: Lock.message
        color: Lock.messageIsError ? Style.danger : Style.muted
        font { family: Style.font; pixelSize: 13 * Style.unit }
    }

    // A screen that is shown takes the keyboard for the field.
    Component.onCompleted: password.forceActiveFocus()
}
