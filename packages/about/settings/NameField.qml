// The computer's name in Settings > About, which can be typed over; Enter,
// or leaving the field, names the computer (About.qml).
import QtQuick
import qs.services
import qs.about

Rectangle {
    id: field

    // The row it stands in (SettingsRow.qml).
    property var row

    width: 220
    height: 30
    color: Theme.surface
    border.color: input.activeFocus ? Theme.accent : Theme.lineStrong

    TextInput {
        id: input

        anchors { left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
        anchors.verticalCenter: parent.verticalCenter
        text: About.deviceName
        color: Theme.textStrong
        selectionColor: Theme.accent
        font { family: Theme.font; pixelSize: Theme.fontSize(12) }
        clip: true
        maximumLength: 64
        onAccepted: focus = false
        onActiveFocusChanged: {
            if (!activeFocus)
                About.setDeviceName(text);
        }
        Keys.onEscapePressed: {
            text = About.deviceName;
            focus = false;
        }
    }
}
