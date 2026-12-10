// A field of the account's pages (PasswordPage.qml, NamePage.qml,
// AddUserPage.qml): typed text, hidden for a password, with a hint while
// empty; Enter goes to the next field, or does what the page does.
import QtQuick
import qs.services

Rectangle {
    id: field

    property alias text: input.text
    property alias placeholder: hint.text
    property bool password
    property bool busy
    property Item next
    signal done

    function forceActiveFocus() {
        input.forceActiveFocus();
    }

    width: 320
    height: 32
    color: Theme.surface
    border.color: input.activeFocus ? Theme.accent : Theme.lineStrong

    TextInput {
        id: input

        anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12 }
        anchors.verticalCenter: parent.verticalCenter
        echoMode: field.password ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        enabled: !field.busy
        color: Theme.textStrong
        selectionColor: Theme.accent
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        clip: true
        onAccepted: {
            if (field.next)
                field.next.forceActiveFocus();
            else
                field.done();
        }

        Text {
            id: hint
            visible: !input.text
            color: Theme.textFaint
            font: input.font
        }
    }
}
