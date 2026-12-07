// A line of text to type in Settings, with its `hint` in it while it is
// empty, which also names it for a screen reader: with `secret`, a password,
// shown as dots; with `search`, a magnifier at its start. Enter sends
// `accepted`, Escape `escaped`. Its text starts at the start of the line in
// every language, as the windows mirror.
import QtQuick
import qs.services

Rectangle {
    id: box

    property alias text: field.text
    property string hint
    property bool secret
    property bool search
    signal accepted
    signal escaped

    function selectAll() {
        field.selectAll();
    }

    width: parent?.width ?? 0
    height: 32
    color: Theme.surface
    border.color: Theme.lineStrong
    // The keyboard goes to the text inside.
    onActiveFocusChanged: {
        if (activeFocus)
            field.forceActiveFocus();
    }

    Icon {
        visible: box.search
        anchors.left: parent.left
        anchors.leftMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        height: 12
        color: Theme.textMuted
        strokeWidth: 1.5
        strokes: "M2.4 7a4.6 4.6 0 1 0 9.2 0a4.6 4.6 0 1 0-9.2 0zM10.4 10.4L14 14"
    }
    TextInput {
        id: field

        Accessible.role: Accessible.EditableText
        Accessible.name: box.hint
        activeFocusOnTab: true

        anchors { left: parent.left; right: parent.right; leftMargin: box.search ? 30 : 12; rightMargin: 12 }
        anchors.verticalCenter: parent.verticalCenter
        echoMode: box.secret ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        color: Theme.textStrong
        selectionColor: Theme.accent
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        horizontalAlignment: TextInput.AlignLeft
        clip: true
        onAccepted: box.accepted()
        Keys.onEscapePressed: box.escaped()

        Text {
            visible: !field.text
            width: parent.width
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
            text: box.hint
            color: Theme.textMuted
            font: field.font
        }
    }
}
