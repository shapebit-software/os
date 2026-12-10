// A password field, with the button that shows or hides what is typed.
import QtQuick

Field {
    id: field

    property bool reveal
    // What the button says to a screen reader, as it shows and as it hides.
    property string showName
    property string hideName

    rightPadding: 44 * Style.unit
    echoMode: reveal ? TextInput.Normal : TextInput.Password
    passwordCharacter: "●"
    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText

    IconButton {
        anchors.right: parent.right
        anchors.rightMargin: 7 * Style.unit
        anchors.verticalCenter: parent.verticalCenter
        iconSize: 16 * Style.unit
        name: field.reveal ? field.hideName : field.showName
        path: "M2 12s3.6-7 10-7s10 7 10 7s-3.6 7-10 7S2 12 2 12zM12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6z"
            + (field.reveal ? "M4 4l16 16" : "")
        onClicked: field.reveal = !field.reveal
    }
}
