// The login screen: the date and the system menus along the top, and in the
// middle the person who signs in and their password.
import QtQml
import QtQuick
import ShapeBit.Greeter
import SddmComponents as Sddm
import ShapeBit.Wallpaper

Item {
    id: root

    // The system's language written right to left, such as Arabic, mirrors
    // the screen.
    LayoutMirroring.enabled: Qt.locale().textDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    property int userIndex: userModel.lastIndex
    // Without a list of users, the name is typed.
    readonly property var user: users.count > 0 ? users.objectAt(Math.max(0, userIndex)) : null
    readonly property string userName: user ? user.name : nameInput.text
    // Signing in with the recovery key in the password's place, which
    // systemd-homed takes (packages/homes/README.md#recovery-key).
    property bool recovering: false
    property bool busy: false
    property string message
    property date now: new Date()

    function displayName(person) { return person.realName !== "" ? person.realName : person.name }

    function login() {
        if (busy || userName === "")
            return
        // SDDM reports a missing session like a wrong password.
        if (sessionModel.count === 0) {
            message = qsTr("No desktop session is installed")
            return
        }
        busy = true
        message = ""
        sddm.login(userName, password.text, sessionModel.lastIndex)
    }

    function closeMenus() { userMenu.open = accessibilityMenu.open = powerMenu.open = false }

    Keys.onEscapePressed: closeMenus()
    Component.onCompleted: (user ? password : nameInput).forceActiveFocus()

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.message = text.loginFailed
            password.clear()
            password.forceActiveFocus()
        }
        function onLoginSucceeded() { veil.opacity = 1 }
    }
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
    // SDDM's own texts, which it ships translated.
    Sddm.TextConstants { id: text }
    Instantiator {
        id: users
        model: userModel
        QtObject {
            required property string name
            required property string realName
        }
    }

    // The selected person's wallpaper, or Winter while a name is typed.
    Choice {
        id: wallpaper
        user: root.user ? root.user.name : ""
    }
    Backdrop {
        anchors.fill: parent
        file: wallpaper.file
        transition: wallpaper.transition
        live: true
        layers: wallpaper.layers
        place: wallpaper.place
        motions: wallpaper.motions
        moving: true
        focusPoint: wallpaper.focusPoint
    }

    // The click that closes an open menu.
    MouseArea {
        anchors.fill: parent
        z: 1
        visible: userMenu.open || accessibilityMenu.open || powerMenu.open
        onClicked: root.closeMenus()
    }

    TopLine {
        anchors.left: parent.left
        anchors.leftMargin: 14 * Style.unit
        now: root.now
    }

    IconButton {
        id: powerButton
        anchors.right: parent.right
        anchors.rightMargin: 12 * Style.unit
        y: 7 * Style.unit
        visible: powerMenu.entries.length > 0
        path: "M12 3v9M6.3 6.3a8 8 0 1 0 11.4 0"
        onClicked: powerMenu.toggle()
    }
    Menu {
        id: powerMenu
        anchors.right: powerButton.right
        anchors.top: powerButton.bottom
        anchors.topMargin: 4 * Style.unit
        returnFocus: password
        entries: [
            { text: text.suspend, available: sddm.canSuspend, run: () => sddm.suspend() },
            { text: text.reboot, available: sddm.canReboot, run: () => sddm.reboot() },
            { text: text.shutdown, available: sddm.canPowerOff, run: () => sddm.powerOff() }
        ].filter(entry => entry.available)
    }
    // The language of the system. SDDM's Wayland greeter cannot switch the
    // language or the keyboard layout, so this only shows it.
    Icon {
        id: language
        anchors.right: powerButton.left
        anchors.rightMargin: 10 * Style.unit
        anchors.verticalCenter: powerButton.verticalCenter
        size: 22 * Style.unit
        path: "M4 3h16a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-9l-4 4v-4H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z"

        Text {
            x: (parent.width - width) / 2
            y: parent.height * 0.395 - height / 2
            text: Qt.locale().name.substring(0, 2).toUpperCase()
            color: Style.text
            font.family: Style.font
            font.pixelSize: 8 * Style.unit
            font.weight: Font.Bold
        }
    }
    IconButton {
        id: accessibilityButton
        anchors.right: language.left
        anchors.rightMargin: 8 * Style.unit
        anchors.verticalCenter: powerButton.verticalCenter
        path: "M12 2a10 10 0 1 0 0 20a10 10 0 1 0 0-20zM12 6.6a.6.6 0 1 0 0 1.2a.6.6 0 1 0 0-1.2z"
            + "M7.5 10.2l4.5 1l4.5-1M12 11.2v3.3l-2.3 3.6M12 14.5l2.3 3.6"
        onClicked: accessibilityMenu.toggle()
    }
    Menu {
        id: accessibilityMenu
        anchors.right: accessibilityButton.right
        anchors.top: accessibilityButton.bottom
        anchors.topMargin: 4 * Style.unit
        returnFocus: password
        entries: [{ text: qsTr("Large text"), checked: Style.unit > 1, run: () => Style.unit = Style.unit > 1 ? 1 : 1.25 }]
    }

    Avatar {
        id: avatar
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -94 * Style.unit
        initials: Names.initials(root.user ? root.displayName(root.user) : root.userName)
    }

    // The person's name; with several people, it opens the list of them.
    Rectangle {
        id: person
        visible: root.user !== null
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: avatar.verticalCenter
        anchors.verticalCenterOffset: 82 * Style.unit
        width: personRow.width + 20 * Style.unit
        height: 34 * Style.unit
        color: personArea.containsMouse && personArea.enabled ? Style.hover : "transparent"
        border.color: activeFocus ? Style.text : "transparent"
        activeFocusOnTab: users.count > 1
        Keys.onReturnPressed: userMenu.toggle()
        Keys.onEnterPressed: userMenu.toggle()
        Keys.onSpacePressed: userMenu.toggle()

        Row {
            id: personRow
            anchors.centerIn: parent
            spacing: 8 * Style.unit

            Text {
                text: root.user ? root.displayName(root.user) : ""
                color: Style.text
                font.family: Style.font
                font.pixelSize: 20 * Style.unit
                font.weight: Font.DemiBold
            }
            Icon {
                visible: users.count > 1
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 1 * Style.unit
                size: 14 * Style.unit
                path: "M6 9l6 6 6-6"
            }
        }
        MouseArea {
            id: personArea
            anchors.fill: parent
            enabled: users.count > 1
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: userMenu.toggle()
        }
    }
    Menu {
        id: userMenu
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: person.bottom
        anchors.topMargin: 4 * Style.unit
        returnFocus: password
        entries: Array.from({ length: users.count }, (_, index) => {
            const name = root.displayName(users.objectAt(index))
            return { text: name, initials: Names.initials(name), run: () => {
                root.userIndex = index
                root.message = ""
                password.clear()
            } }
        })
    }
    Field {
        id: nameInput
        visible: root.user === null
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: person.verticalCenter
        width: 346 * Style.unit
        enabled: !root.busy
        placeholderText: text.userName
        inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
        onAccepted: password.forceActiveFocus()
    }

    PasswordField {
        id: password
        anchors.left: nameInput.left
        anchors.right: submit.left
        anchors.verticalCenter: avatar.verticalCenter
        anchors.verticalCenterOffset: (root.user ? 144 : 140) * Style.unit
        enabled: !root.busy
        placeholderText: root.recovering ? qsTr("Recovery key") : text.password
        onAccepted: root.login()
    }
    IconButton {
        id: submit
        anchors.right: nameInput.right
        anchors.verticalCenter: password.verticalCenter
        width: 47 * Style.unit
        height: password.height
        fill: Style.accent
        opacity: root.busy ? 0.6 : 1
        path: "M5 12h14M13 6l6 6l-6 6"
        onClicked: root.login()
    }
    Text {
        id: status
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: password.bottom
        anchors.topMargin: 12 * Style.unit
        width: nameInput.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.message !== "" ? root.message : keyboard.capsLock ? text.capslockWarning
            : root.recovering ? qsTr("Type your recovery key, then choose a new password in Settings > Account.") : ""
        color: root.message !== "" ? Style.danger : Style.muted
        font.family: Style.font
        font.pixelSize: 13 * Style.unit
    }
    // Forgot the password: the recovery key opens the home in its place.
    Text {
        visible: root.user !== null || nameInput.text !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: status.bottom
        anchors.topMargin: 8 * Style.unit
        text: root.recovering ? qsTr("Use your password") : qsTr("Forgot your password?")
        color: forgot.containsMouse ? Style.text : Style.muted
        font.family: Style.font
        font.pixelSize: 13 * Style.unit
        font.underline: true
        Accessible.role: Accessible.Button
        Accessible.name: text

        MouseArea {
            id: forgot
            anchors.fill: parent
            anchors.margins: -6 * Style.unit
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.recovering = !root.recovering
                root.message = ""
                password.clear()
                password.forceActiveFocus()
            }
        }
    }

    // The night color of the boot splash and of the moments before the
    // desktop (Style.night): the screen fades in from it, and back to it once
    // the person is signed in, so neither change is a jump.
    Rectangle {
        id: veil
        anchors.fill: parent
        z: 2
        color: Style.night
        Component.onCompleted: opacity = 0

        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
    }
}
