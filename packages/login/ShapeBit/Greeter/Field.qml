// A text field with a placeholder, such as for a name.
import QtQuick
import QtQuick.Templates as T

T.TextField {
    id: input

    // Whether what was typed was refused, such as a wrong password.
    property bool error

    implicitHeight: 44 * Style.unit
    leftPadding: 14 * Style.unit
    rightPadding: 14 * Style.unit
    verticalAlignment: TextInput.AlignVCenter
    color: Style.text
    placeholderTextColor: Style.muted
    selectionColor: Style.accent
    selectedTextColor: Style.text
    font.family: Style.font
    font.pixelSize: 15 * Style.unit

    background: Rectangle {
        color: Style.field
        border.color: input.error ? Style.danger : Style.border
    }
    // T.TextField draws no placeholder by itself.
    Text {
        anchors.left: parent.left
        anchors.leftMargin: input.LayoutMirroring.enabled ? input.rightPadding : input.leftPadding
        anchors.verticalCenter: parent.verticalCenter
        visible: input.text === "" && input.preeditText === ""
        text: input.placeholderText
        color: input.placeholderTextColor
        font: input.font
    }
}
